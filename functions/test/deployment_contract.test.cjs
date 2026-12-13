const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
process.env.GCLOUD_PROJECT='demo-vibzcheck';
const handlers=require('../lib/index');
const root=path.resolve(__dirname,'../..');
test('compiled backend exports eleven callables and two Firestore triggers',()=>{
 const callables=['createRoom','joinRoom','getRoomInvite','leaveRoom','removeRoomMember','addRoomTrack','removeRoomTrack','setTrackVote','recordTrackListen','spotifySearchTracks','spotifyGetArtistGenres'];
 assert.equal(Object.keys(handlers).length,13);
 for(const name of callables){assert.equal(typeof handlers[name],'function');assert.ok(handlers[name].__endpoint.callableTrigger);}
 for(const name of ['onRoomTrackAdded','onRoomMessageAdded']){
  assert.equal(handlers[name].__endpoint.eventTrigger.eventType,'google.cloud.firestore.document.v1.created');
 }
});
test('every named client callable exists in the compiled backend',()=>{
 for(const file of ['lib/data/firebase_repository.dart','lib/services/spotify_service.dart']){
  const source=fs.readFileSync(path.join(root,file),'utf8');
  const matches=source.matchAll(/(?:_call|httpsCallable)\('([A-Za-z]+)'/g);
  for(const match of matches)assert.equal(typeof handlers[match[1]],'function',match[1]);
 }
});
test('deployment uses Node 22 compiled entry point and automatic build',()=>{
 const pkg=require('../package.json');const config=require('../../firebase.json');
 assert.equal(pkg.engines.node,'22');assert.equal(pkg.main,'lib/index.js');
 assert.ok(config.functions[0].predeploy.some(command=>command.includes('run build')));
 for(const name of ['firestore','storage','remoteconfig'])assert.ok(config[name]);
});
