const {test}=require('node:test');
const assert=require('node:assert/strict');
function fresh(){delete require.cache[require.resolve('../lib/spotify/spotifyService')];return new (require('../lib/spotify/spotifyService').SpotifyService)('test-client','test-secret');}
const response=(status,data,headers={})=>({ok:status>=200&&status<300,status,headers:new Headers(headers),json:async()=>data});
test('expired Spotify token refreshes once without exposing credentials',async()=>{
 const previous=global.fetch;let tokenCalls=0,searchCalls=0;
 global.fetch=async(url)=>String(url).includes('/api/token')?response(200,{access_token:`token${++tokenCalls}`,expires_in:3600}):++searchCalls===1?response(401,{}):response(200,{tracks:{items:[{id:'t1',name:'Track',uri:'spotify:track:t1',preview_url:null}]}});
 try{const tracks=await fresh().searchTracks('track',20);assert.equal(tracks.length,1);assert.equal(tracks[0].preview_url,null);assert.equal(tokenCalls,2);assert.equal(searchCalls,2);}finally{global.fetch=previous;}
});
test('Spotify rate limit produces bounded retry guidance',async()=>{
 const previous=global.fetch;
 global.fetch=async(url)=>String(url).includes('/api/token')?response(200,{access_token:'test',expires_in:3600}):response(429,{}, {'retry-after':'12'});
 try{await assert.rejects(()=>fresh().searchTracks('track',20),e=>e.code==='resource-exhausted'&&e.details.retryAfter==='12');}finally{global.fetch=previous;}
});
test('Spotify auth failure does not echo upstream response or secret',async()=>{
 const previous=global.fetch;global.fetch=async()=>response(401,{error:'sensitive-upstream-response'});
 try{await assert.rejects(()=>fresh().searchTracks('track',20),e=>e.code==='unavailable'&&!e.message.includes('test-secret')&&!e.message.includes('sensitive'));}finally{global.fetch=previous;}
});
test('invalid Spotify search payload is rejected',async()=>{
 const previous=global.fetch;global.fetch=async(url)=>String(url).includes('/api/token')?response(200,{access_token:'test',expires_in:3600}):response(200,{unexpected:[]});
 try{await assert.rejects(()=>fresh().searchTracks('track',20),/invalid search response/);}finally{global.fetch=previous;}
});

test('development-mode search caps result count and specifies a catalog market',async()=>{
 const previous=global.fetch;let requested;
 global.fetch=async(url)=>String(url).includes('/api/token')?response(200,{access_token:'test',expires_in:3600}):(requested=new URL(url),response(200,{tracks:{items:[]}}));
 try{await fresh().searchTracks('track',20);assert.equal(requested.searchParams.get('limit'),'10');assert.equal(requested.searchParams.get('market'),'US');}finally{global.fetch=previous;}
});
