import {initializeApp} from 'firebase-admin/app';
import {getMessaging} from 'firebase-admin/messaging';
import {onCall, HttpsError, CallableRequest} from 'firebase-functions/v2/https';
import {onDocumentCreated} from 'firebase-functions/v2/firestore';
import {defineSecret} from 'firebase-functions/params';
import {setGlobalOptions} from 'firebase-functions/v2';
import {SpotifyService} from './spotify/spotifyService';
import * as actions from './roomActions';
initializeApp();
setGlobalOptions({maxInstances:5, region:'us-central1'});
const clientId=defineSecret('SPOTIFY_CLIENT_ID'), clientSecret=defineSecret('SPOTIFY_CLIENT_SECRET');
const secrets=[clientId,clientSecret];
function uid(r:CallableRequest):string {if (!r.auth) throw new HttpsError('unauthenticated','Sign in first.'); return r.auth.uid;}
function service(){return new SpotifyService(clientId.value(),clientSecret.value());}
export const createRoom=onCall(r=>actions.createRoom(uid(r),r.data??{}));
export const joinRoom=onCall(r=>actions.joinRoom(uid(r),r.data??{}));
export const getRoomInvite=onCall(r=>actions.getInvite(uid(r),actions.id(r.data?.roomId)));
export const leaveRoom=onCall(r=>actions.leaveRoom(uid(r),actions.id(r.data?.roomId)));
export const removeRoomMember=onCall(r=>actions.leaveRoom(uid(r),actions.id(r.data?.roomId),actions.id(r.data?.userId)));
export const removeRoomTrack=onCall(r=>actions.removeTrack(uid(r),actions.id(r.data?.roomId),actions.id(r.data?.trackId)));
export const setTrackVote=onCall(r=>{
 const user=uid(r);if(typeof r.data?.selected!=='boolean')throw new HttpsError('invalid-argument','selected must be boolean.');
 return actions.setVote(user,actions.id(r.data?.roomId),actions.id(r.data?.trackId),r.data?.selected);
});
export const recordTrackListen=onCall(r=>actions.recordListen(uid(r),actions.id(r.data?.roomId),actions.id(r.data?.trackId)));
export const spotifySearchTracks=onCall({secrets},async r=>{
 uid(r);const query=actions.text(r.data?.query,'query',100);
 const spotify=service();
 const tracks=await spotify.searchTracks(query,10);
 // Genre availability varies by Spotify app permissions. Search remains usable.
 const genres=await spotify.getArtistGenreMap(tracks.flatMap(t=>(t.artists??[]).map(a=>a.id??'').filter(Boolean))).catch(()=>({} as Record<string,string[]>));
 const tagged=tracks.map(track=>{
   const tags=[...new Set((track.artists??[]).flatMap(a=>genres[a.id??'']??[]))];
   const moodTags:string[]=[];
   if(tags.some(t=>/ambient|chill|downtempo|lo-fi/.test(t)))moodTags.push('Chill');
   if(tags.some(t=>/ambient|classical|instrumental|lo-fi/.test(t)))moodTags.push('Focus');
   if(tags.some(t=>/dance|edm|metal|rock/.test(t)))moodTags.push('Energy');
   if(tags.some(t=>/pop|disco|funk/.test(t)))moodTags.push('Happy');
   if(tags.some(t=>/ambient|acoustic|classical/.test(t)))moodTags.push('Calm');
   return {...track,genres:tags,moodTags};
 });
 await Promise.all(tagged.map(track=>actions.db().collection('spotifyTracks').doc(track.id!).set({raw:track,genres:track.genres,moodTags:track.moodTags,metadataUpdatedAt:new Date()})));
 return {tracks:tagged};
});
export const spotifyGetArtistGenres=onCall({secrets},async r=>{
 uid(r);if(!Array.isArray(r.data?.artistIds)||r.data?.artistIds.length>50) throw new HttpsError('invalid-argument','Invalid artists.');
 return {genres:await service().getArtistGenres(r.data?.artistIds.map(actions.id))};
});
export const addRoomTrack=onCall({secrets},async r=>{
 const user=uid(r),roomId=actions.id(r.data?.roomId),trackId=actions.id(r.data?.spotifyId);
 await actions.db().runTransaction(tx=>actions.requireMember(tx,roomId,user));
 const cached=await actions.db().collection('spotifyTracks').doc(trackId).get();
 const fresh=cached.exists && cached.data()?.metadataUpdatedAt?.toMillis()>Date.now()-3600000;
 const track=fresh ? cached.data()!.raw as import('./spotify/spotifyTypes').SpotifyTrack : await service().getTrack(trackId);
 await actions.addTrack(user,roomId,trackId,{
   name:track.name??'Untitled',artistName:(track.artists??[]).map(a=>a.name??'Unknown artist'),
   artistIds:(track.artists??[]).map(a=>a.id??''),albumArtURL:track.album?.images?.[0]?.url??null,
   spotifyUri:track.uri??`spotify:track:${trackId}`,previewUrl:track.preview_url??null,
   genres:cached.data()?.genres??[],moodTags:cached.data()?.moodTags??[],cachePermitted:false,
 });
});
// Deterministic per-event/per-recipient outbox: duplicate trigger delivery cannot
// send repeated notifications. An uncertain send is not retried to avoid duplicates.
async function notify(eventId:string,roomId:string,actor:string,body:string,preference:string){
 const members=await actions.db().collection('roomMembers').doc(roomId).collection('members').where('isActive','==',true).get();
 await Promise.all(members.docs.filter(m=>m.id!==actor).map(async member=>{
   const user=await actions.db().collection('users').doc(member.id).get();
   if(user.data()?.pushNotificationsEnabled!==true || user.data()?.[preference]===false)return;
   const devices=await user.ref.collection('devices').get();
   const fids=devices.docs.map(d=>d.data().fid).filter((fid):fid is string=>typeof fid==='string').slice(0,500);
   if(!fids.length)return;
   const receipt=actions.db().collection('_notificationReceipts').doc(`${eventId}_${member.id}`);
   const claimed=await actions.db().runTransaction(async tx=>{
    if((await tx.get(receipt)).exists)return false;
    tx.create(receipt,{roomId,claimedAt:new Date()});return true;
   });
   if(!claimed)return;
   try {await getMessaging().sendEachForMulticast({fids,notification:{title:'Vibzcheck',body},data:{roomId,recipientUid:member.id},android:{priority:'high'}});await receipt.update({status:'sent'});}
   catch {await receipt.update({status:'failed'});}
 }));
}
export const onRoomTrackAdded=onDocumentCreated('rooms/{roomId}/songs/{songId}',async event=>{
 const song=event.data?.data();if(!song)return;
 await notify(event.id,event.params.roomId,song.addedByUid,'A new track was added to your room.','trackAddedEnabled');
});
export const onRoomMessageAdded=onDocumentCreated('rooms/{roomId}/messages/{messageId}',async event=>{
 const message=event.data?.data();if(!message)return;
 await notify(event.id,event.params.roomId,message.senderUid,'New message in your room.','chatMessageEnabled');
});
