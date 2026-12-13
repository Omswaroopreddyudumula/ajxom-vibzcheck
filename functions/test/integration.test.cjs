const {test,before,after}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const {initializeApp,deleteApp}=require('firebase-admin/app');
const {initializeTestEnvironment,assertSucceeds,assertFails}=require('@firebase/rules-unit-testing');
const {doc,getDoc,setDoc,serverTimestamp}=require('firebase/firestore');
const {ref,uploadBytes}=require('firebase/storage');
const actions=require('../lib/roomActions');
let env,app,roomId;
const projectId='demo-vibzcheck';
before(async()=>{
 app=initializeApp({projectId});
 env=await initializeTestEnvironment({projectId,firestore:{rules:fs.readFileSync('../firestore.rules','utf8')},storage:{rules:fs.readFileSync('../storage.rules','utf8')}});
 await env.clearFirestore();
 roomId=(await actions.createRoom('owner',{name:'Integration Room',tags:['Focus']})).roomId;
});
after(async()=>{await env?.cleanup();await deleteApp(app);});
test('invite join is idempotent under concurrent requests and restores membership',async()=>{
 const code=(await actions.getInvite('owner',roomId)).code;
 await Promise.all(Array.from({length:4},()=>actions.joinRoom('member',{code})));
 assert.equal((await actions.roomRef(roomId).get()).data().memberCount,2);
 await actions.leaveRoom('member',roomId);
 await actions.joinRoom('member',{code});
 assert.equal((await actions.roomRef(roomId).get()).data().memberCount,2);
 assert((await actions.db().doc(`userRooms/member/rooms/${roomId}`).get()).exists);
});
test('invalid and expired invitations are rejected',async()=>{
 await assert.rejects(()=>actions.joinRoom('other',{code:'NOPE'}),{code:'not-found'});
 const code=(await actions.getInvite('owner',roomId)).code;
 await actions.db().doc(`roomInvites/${code}`).update({expiresAt:require('firebase-admin/firestore').Timestamp.fromMillis(0)});
 await assert.rejects(()=>actions.joinRoom('other',{code}),{code:'not-found'});
});
test('concurrent duplicate adds create one track and correct count',async()=>{
 const results=await Promise.allSettled(Array.from({length:4},()=>actions.addTrack('owner',roomId,'track1',{name:'Synthetic track',artistName:['Artist'],cachePermitted:false})));
 assert.equal(results.filter(r=>r.status==='fulfilled').length,1);
 assert.equal((await actions.roomRef(roomId).get()).data().trackCount,1);
});
test('concurrent repeated votes and revocation maintain exact aggregate',async()=>{
 await Promise.all(Array.from({length:4},()=>actions.setVote('member',roomId,'track1',true)));
 await actions.setVote('owner',roomId,'track1',true);
 assert.equal((await actions.roomRef(roomId).collection('songs').doc('track1').get()).data().voteCount,2);
 await actions.setVote('member',roomId,'track1',false);
 assert.equal((await actions.roomRef(roomId).collection('songs').doc('track1').get()).data().voteCount,1);
});
test('listen signal is deduplicated per member and track',async()=>{
 await Promise.all([actions.recordListen('member',roomId,'track1'),actions.recordListen('member',roomId,'track1')]);
 assert.equal((await actions.roomRef(roomId).collection('songs').doc('track1').get()).data().listenCount,1);
});
test('owner-only operations and membership checks reject unauthorized users',async()=>{
 await assert.rejects(()=>actions.removeTrack('member',roomId,'track1'),{code:'permission-denied'});
 await assert.rejects(()=>actions.setVote('stranger',roomId,'track1',true),{code:'permission-denied'});
 await assert.rejects(()=>actions.leaveRoom('owner',roomId),{code:'failed-precondition'});
});
test('Firestore rules allow member read but reject anonymous and forged writes',async()=>{
 const member=env.authenticatedContext('member').firestore();
 const stranger=env.authenticatedContext('stranger').firestore();
 await assertSucceeds(getDoc(doc(member,`rooms/${roomId}`)));
 await assertFails(getDoc(doc(stranger,`rooms/${roomId}`)));
 await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(),`rooms/${roomId}`)));
 await assertFails(setDoc(doc(member,`rooms/${roomId}/songs/forged`),{voteCount:999}));
 await assertFails(setDoc(doc(member,'roomMembers/fake/members/member'),{isActive:true}));
});
test('chat rules enforce author boundary length and immutable message content',async()=>{
 const client=env.authenticatedContext('member').firestore();
 const message={senderUid:'member',displayName:'Listener',messageType:'text',text:'Hello',relatedSpotifyTrackId:null,sentAt:serverTimestamp()};
 const target=doc(client,`rooms/${roomId}/messages/retry1`);
 await assertSucceeds(setDoc(target,message));
 await assertSucceeds(setDoc(target,{...message,sentAt:serverTimestamp()}));
 await assertFails(setDoc(target,{...message,text:'Changed',sentAt:serverTimestamp()}));
 await assertFails(setDoc(doc(client,`rooms/${roomId}/messages/forged`),{...message,senderUid:'owner'}));
 await assertFails(setDoc(doc(client,`rooms/${roomId}/messages/tooLong`),{...message,text:'x'.repeat(501)}));
});
test('profile and Storage rules enforce ownership and content type',async()=>{
 const own=env.authenticatedContext('member');
 const profile={displayName:'Listener',preferredGenreTags:[],pushNotificationsEnabled:false,darkMode:false};
 await assertSucceeds(setDoc(doc(own.firestore(),'users/member'),profile));
 await assertFails(setDoc(doc(own.firestore(),'users/owner'),profile));
 await assertFails(setDoc(doc(own.firestore(),'users/member'),{...profile,role:'admin'}));
 await assertSucceeds(uploadBytes(ref(own.storage(),'users/member/avatar'),new Uint8Array([1,2]),{contentType:'image/png'}));
 await assertFails(uploadBytes(ref(own.storage(),'users/owner/avatar'),new Uint8Array([1,2]),{contentType:'image/png'}));
 await assertFails(uploadBytes(ref(own.storage(),'users/member/avatar'),new Uint8Array([1,2]),{contentType:'text/html'}));
});
test('notification binding accepts own FID and rejects impersonation or legacy token writes',async()=>{
 const client=env.authenticatedContext('member').firestore();
 await assertSucceeds(setDoc(doc(client,'users/member/devices/fixturefid'),{fid:'fixturefid',updatedAt:serverTimestamp()}));
 await assertFails(setDoc(doc(client,'users/owner/devices/fixturefid'),{fid:'fixturefid',updatedAt:serverTimestamp()}));
 await assertFails(setDoc(doc(client,'users/member/devices/token'),{token:'legacy',updatedAt:serverTimestamp()}));
});
test('removed member immediately loses reads chat and votes',async()=>{
 await actions.leaveRoom('owner',roomId,'member');
 const client=env.authenticatedContext('member').firestore();
 await assertFails(getDoc(doc(client,`rooms/${roomId}`)));
 await assert.rejects(()=>actions.setVote('member',roomId,'track1',true),{code:'permission-denied'});
});
test('repeated owner removal never decrements count twice',async()=>{
 await actions.removeTrack('owner',roomId,'track1');
 await actions.removeTrack('owner',roomId,'track1');
 assert.equal((await actions.roomRef(roomId).get()).data().trackCount,0);
});
