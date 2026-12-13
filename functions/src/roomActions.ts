import {getFirestore, FieldValue, Timestamp, Transaction} from 'firebase-admin/firestore';
import {HttpsError} from 'firebase-functions/v2/https';
import {randomBytes} from 'node:crypto';

export const db = () => getFirestore();
export function text(value: unknown, name: string, max = 100): string {
  if (typeof value !== 'string' || !value.trim() || value.trim().length > max) {
    throw new HttpsError('invalid-argument', `Invalid ${name}.`);
  }
  return value.trim();
}
export function id(value: unknown): string {
  const result = text(value, 'identifier', 128);
  if (!/^[A-Za-z0-9_-]+$/.test(result)) throw new HttpsError('invalid-argument', 'Invalid identifier.');
  return result;
}
export const roomRef = (roomId: string) => db().collection('rooms').doc(roomId);
export const memberRef = (roomId: string, uid: string) => db().collection('roomMembers').doc(roomId).collection('members').doc(uid);
export async function requireMember(tx: Transaction, roomId: string, uid: string, owner = false) {
  const room = await tx.get(roomRef(roomId));
  const member = await tx.get(memberRef(roomId, uid));
  if (!room.exists) throw new HttpsError('not-found', 'Room no longer exists.');
  if (!member.exists || member.data()?.isActive !== true || (owner && room.data()?.ownerId !== uid)) {
    throw new HttpsError('permission-denied', 'Room access denied.');
  }
  return room;
}
export async function createRoom(uid: string, data: any) {
  const name = text(data.name, 'room name', 60);
  const tags = Array.isArray(data.tags) ? data.tags.filter((v: unknown) => typeof v === 'string' && v.length <= 30).slice(0, 8) : [];
  const room = db().collection('rooms').doc();
  const code = randomBytes(5).toString('hex').toUpperCase();
  await db().runTransaction(async tx => {
    const invite = db().collection('roomInvites').doc(code);
    if ((await tx.get(invite)).exists) throw new HttpsError('aborted', 'Please retry room creation.');
    tx.create(room, {roomName:name, ownerId:uid, inviteCode:code, isPublic:false, coverImageUrl:null, memberCount:1, trackCount:0, tags, createdAt:FieldValue.serverTimestamp()});
    tx.create(memberRef(room.id, uid), {role:'owner',isActive:true,joinedAt:FieldValue.serverTimestamp()});
    tx.set(db().collection('userRooms').doc(uid).collection('rooms').doc(room.id), {roomId:room.id, joinedAt:FieldValue.serverTimestamp()});
    tx.create(invite, {roomId:room.id, expiresAt:Timestamp.fromMillis(Date.now()+7*86400000)});
  });
  return {roomId:room.id};
}
export async function joinRoom(uid: string, data: any) {
  const code = text(data.inviteCode ?? data.code, 'invite code', 20).toUpperCase();
  return db().runTransaction(async tx => {
    const invite = await tx.get(db().collection('roomInvites').doc(code));
    if (!invite.exists || invite.data()?.expiresAt?.toMillis() < Date.now()) throw new HttpsError('not-found','Invitation is invalid or expired.');
    const roomId = id(invite.data()?.roomId);
    const room = await tx.get(roomRef(roomId));
    const member = await tx.get(memberRef(roomId,uid));
    if (!room.exists) throw new HttpsError('not-found','Room no longer exists.');
    const active = member.data()?.isActive === true;
    if (!active && (room.data()?.memberCount ?? 0) >= 50) throw new HttpsError('resource-exhausted','Room is full.');
    tx.set(memberRef(roomId,uid), {role:room.data()?.ownerId===uid?'owner':'member',isActive:true,joinedAt:FieldValue.serverTimestamp()}, {merge:true});
    tx.set(db().collection('userRooms').doc(uid).collection('rooms').doc(roomId), {roomId,joinedAt:FieldValue.serverTimestamp()});
    if (!active) tx.update(room.ref,{memberCount:FieldValue.increment(1)});
    return {roomId};
  });
}
export async function getInvite(uid: string, roomId: string) {
  return db().runTransaction(async tx => {
    const room = await requireMember(tx,roomId,uid,true);
    const code = room.data()!.inviteCode;
    tx.set(db().collection('roomInvites').doc(code), {roomId,expiresAt:Timestamp.fromMillis(Date.now()+7*86400000)});
    return {code};
  });
}
export async function leaveRoom(uid: string, roomId: string, target = uid) {
  await db().runTransaction(async tx => {
    const room = await requireMember(tx,roomId,uid,target!==uid);
    const member = await tx.get(memberRef(roomId,target));
    if (room.data()?.ownerId===target) throw new HttpsError('failed-precondition','The owner cannot leave or be removed.');
    if (member.data()?.isActive!==true) return;
    tx.update(member.ref,{isActive:false});
    tx.delete(db().collection('userRooms').doc(target).collection('rooms').doc(roomId));
    tx.update(room.ref,{memberCount:FieldValue.increment(-1)});
  });
}
export async function addTrack(uid: string, roomId: string, trackId: string, metadata: Record<string,unknown>) {
  await db().runTransaction(async tx => {
    const room = await requireMember(tx,roomId,uid);
    const song = room.ref.collection('songs').doc(trackId);
    if ((await tx.get(song)).exists) throw new HttpsError('already-exists','Track already in room.');
    if ((room.data()?.trackCount ?? 0)>=100) throw new HttpsError('resource-exhausted','Room queue is full.');
    tx.create(song,{...metadata,spotifyTrackId:trackId,addedByUid:uid,voteCount:0,listenCount:0,isCurrentlyPlaying:false,isPlayed:false,queuePosition:room.data()?.trackCount ?? 0,addedAt:FieldValue.serverTimestamp(),playedAt:null});
    tx.update(room.ref,{trackCount:FieldValue.increment(1)});
  });
}
export async function removeTrack(uid: string, roomId: string, trackId: string) {
  await db().runTransaction(async tx => {
    const room = await requireMember(tx,roomId,uid,true);
    const track = await tx.get(room.ref.collection('songs').doc(trackId));
    if (!track.exists) return;
    tx.delete(track.ref);
    tx.update(room.ref,{trackCount:FieldValue.increment(-1)});
  });
}
export async function setVote(uid: string, roomId: string, trackId: string, selected: boolean) {
  await db().runTransaction(async tx => {
    const room = await requireMember(tx,roomId,uid);
    const track = await tx.get(room.ref.collection('songs').doc(trackId));
    const vote = await tx.get(room.ref.collection('songs').doc(trackId).collection('votes').doc(uid));
    if (!track.exists) throw new HttpsError('not-found','Track no longer exists.');
    const previous = vote.exists ? Number(vote.data()?.voteValue ?? 0) : 0;
    const next = selected ? 1 : 0;
    if (next===previous) return;
    if (selected) tx.set(vote.ref,{uid,roomId,roomSongId:trackId,spotifyTrackId:trackId,voteValue:1,votedAt:FieldValue.serverTimestamp()});
    else tx.delete(vote.ref);
    tx.update(track.ref,{voteCount:FieldValue.increment(next-previous)});
  });
}
export async function recordListen(uid: string, roomId: string, trackId: string) {
  await db().runTransaction(async tx => {
    const room = await requireMember(tx,roomId,uid);
    const track = await tx.get(room.ref.collection('songs').doc(trackId));
    const listen = await tx.get(room.ref.collection('songs').doc(trackId).collection('listens').doc(uid));
    if (!track.exists) throw new HttpsError('not-found','Track no longer exists.');
    if (listen.exists) return;
    tx.create(listen.ref,{uid,at:FieldValue.serverTimestamp()});
    tx.update(track.ref,{listenCount:FieldValue.increment(1)});
  });
}
