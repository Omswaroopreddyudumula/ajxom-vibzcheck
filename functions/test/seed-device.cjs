// Synthetic data for a demo-* project only. Never writes to production.
if(!process.env.FIRESTORE_EMULATOR_HOST) throw Error('Emulator required');
const {initializeApp}=require('firebase-admin/app');
const {getFirestore,Timestamp}=require('firebase-admin/firestore');
initializeApp({projectId:'demo-vibzcheck'});
getFirestore().doc('spotifyTracks/integrationTrack1').set({metadataUpdatedAt:Timestamp.now(),raw:{id:'integrationTrack1',name:'Synthetic emulator track',uri:'spotify:track:integrationTrack1',artists:[{id:'integrationArtist',name:'Integration Artist'}],album:{images:[]},preview_url:null}}).then(()=>process.exit(0)).catch(e=>{console.error(e);process.exit(1)});
