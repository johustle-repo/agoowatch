const { test, before, after, beforeEach } = require('node:test');
const { initializeTestEnvironment, assertSucceeds, assertFails } = require('@firebase/rules-unit-testing');
const { doc, setDoc, updateDoc, getDoc } = require('firebase/firestore');
const { ref, set, get, update } = require('firebase/database');
const fs = require('node:fs');
const enabled = !!process.env.FIRESTORE_EMULATOR_HOST && !!process.env.FIREBASE_DATABASE_EMULATOR_HOST;
let env;
before(async () => {
  if (!enabled) return;
  env = await initializeTestEnvironment({projectId:'demo-agoowatch',firestore:{rules:fs.readFileSync('../firestore.rules','utf8')},database:{rules:fs.readFileSync('../database.rules.json','utf8')}});
});
beforeEach(async () => {
  if (!enabled) return;
  await env.clearFirestore(); await env.clearDatabase();
  await env.withSecurityRulesDisabled(async ctx => {
    for (const uid of ['owner','member','suspended']) {
      const access = {role:uid === 'owner' ? 'admin' : 'user',status:uid === 'suspended' ? 'suspended' : 'active'};
      await setDoc(doc(ctx.firestore(),'access',uid),access);
      await set(ref(ctx.database(),`access/${uid}`),access);
      await setDoc(doc(ctx.firestore(),'users',uid),{uid,email:`${uid}@example.com`,...access});
    }
    await setDoc(doc(ctx.firestore(),'admin_audit','event'),{action:'test'});
    await set(ref(ctx.database(),'latest_weather_data'),{temperature:28});
    await set(ref(ctx.database(),'reports','r1'),report('member','r1'));
    await setDoc(doc(ctx.firestore(),'reports','r1'),report('member','r1'));
  });
});
after(async()=> { if(env) await env.cleanup(); });
function member(uid='member', extra={}) { return env.authenticatedContext(uid,{email:`${uid}@example.com`,email_verified:true,...extra}); }
function report(uid='member',id='new') { return {id,uid,status:'CAUTION',note:'Water on road',lat:16,lng:120,road:'Test road',ts:Date.now(),imageUrl:''}; }
const secureTest = (name, fn) => test(name,{skip:!enabled},fn);
secureTest('members cannot forge roles, access records, or admin claims through profiles',async()=> {
  const ctx=member();
  await assertFails(updateDoc(doc(ctx.firestore(),'users','member'),{role:'admin'}));
  await assertFails(setDoc(doc(ctx.firestore(),'access','member'),{role:'admin',status:'active'}));
  await assertFails(set(ref(ctx.database(),'access/member'),{role:'admin',status:'active'}));
  await assertSucceeds(updateDoc(doc(ctx.firestore(),'users','member'),{displayName:'Member',vehicleType:'Car'}));
});
secureTest('new profiles may only register as active regular users',async()=> {
  const ctx=member('new');
  await assertFails(setDoc(doc(ctx.firestore(),'users','new'),{uid:'new',email:'new@example.com',role:'admin',status:'active'}));
  await assertSucceeds(setDoc(doc(ctx.firestore(),'users','new'),{uid:'new',email:'new@example.com',role:'user',status:'active'}));
});
secureTest('administrator reads need both a claim and server-owned active access',async()=> {
  await assertSucceeds(getDoc(doc(member('owner',{admin:true}).firestore(),'admin_audit','event')));
  await assertFails(getDoc(doc(member('owner').firestore(),'admin_audit','event')));
  await assertFails(getDoc(doc(member('member',{admin:true}).firestore(),'admin_audit','event')));
  await assertFails(getDoc(doc(member().firestore(),'users','owner')));
});
secureTest('suspension blocks database data even with an existing verified token',async()=> {
  const ctx=member('suspended',{admin:true});
  await assertFails(get(ref(ctx.database(),'latest_weather_data')));
  await assertFails(getDoc(doc(ctx.firestore(),'reports','r1')));
  await assertFails(updateDoc(doc(ctx.firestore(),'users','suspended'),{status:'active'}));
  await assertSucceeds(getDoc(doc(ctx.firestore(),'access','suspended')));
});
secureTest('only station credentials may write telemetry and nobody can client-write hazards',async()=> {
  await assertSucceeds(set(ref(member('station',{sensor:true}).database(),'devices/sensor-node-01/latest'),{temperature:31,flood:'NO FLOOD'}));
  await assertSucceeds(set(ref(member('station',{sensor:true}).database(),'devices/sensor-node-01/history/sample'),{temperature:31}));
  await assertSucceeds(get(ref(member().database(),'devices/sensor-node-01/latest')));
  await assertFails(set(ref(member().database(),'devices/sensor-node-01/latest'),{temperature:99}));
  await assertFails(set(ref(member('station',{sensor:true}).database(),'devices/sensor-node-01/admin'),{role:'admin'}));
  await assertSucceeds(get(ref(member().database(),'latest_weather_data')));
  await assertFails(set(ref(member().database(),'latest_weather_data'),{temperature:99}));
  await assertSucceeds(set(ref(member('station',{sensor:true}).database(),'latest_weather_data'),{temperature:29}));
  await assertFails(set(ref(member('owner',{admin:true}).database(),'sites/site'),{lat:16,lng:120,status:'CRITICAL'}));
  await assertFails(get(ref(env.unauthenticatedContext().database(),'latest_weather_data')));
});
secureTest('report authors cannot forge reviews or overwrite reviewed submissions',async()=> {
  const ctx=member();
  await assertSucceeds(set(ref(ctx.database(),'reports/new'),report()));
  await assertSucceeds(setDoc(doc(ctx.firestore(),'reports','new'),report()));
  await assertFails(update(ref(ctx.database(),'reports/r1'),{reviewStatus:'approved'}));
  await assertFails(updateDoc(doc(ctx.firestore(),'reports','r1'),{reviewStatus:'approved'}));
  await assertFails(set(ref(ctx.database(),'reports/forged'),{...report('member','forged'),reviewStatus:'approved'}));
  await assertFails(setDoc(doc(ctx.firestore(),'reports','forged'),{...report('member','forged'),reviewStatus:'approved'}));
  await assertFails(set(ref(ctx.database(),'reports/other'),report('owner','other')));
});
secureTest('client cannot forge advisories or audit history even as admin',async()=> {
  const ctx=member('owner',{admin:true});
  await assertFails(setDoc(doc(ctx.firestore(),'admin_audit','forged'),{action:'test'}));
  await assertFails(setDoc(doc(ctx.firestore(),'advisories','forged'),{title:'Forged'}));
});
