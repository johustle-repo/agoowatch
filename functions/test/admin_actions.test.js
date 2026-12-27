const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const enabled = !!process.env.FIREBASE_AUTH_EMULATOR_HOST && !!process.env.FIRESTORE_EMULATOR_HOST && !!process.env.FIREBASE_DATABASE_EMULATOR_HOST;
let auth, db, rtdb, action, app;
before(async()=> {
  if(!enabled) return;
  process.env.FIREBASE_CONFIG = JSON.stringify({projectId:'demo-agoowatch',databaseURL:'https://demo-agoowatch-default-rtdb.firebaseio.com'});
  action = require('../index').adminAction;
  app = require('firebase-admin/app').getApp();
  auth = require('firebase-admin/auth').getAuth();
  db = require('firebase-admin/firestore').getFirestore();
  rtdb = require('firebase-admin/database').getDatabase();
  for(const uid of ['owner','member','unverified']) {
    try { await auth.deleteUser(uid); } catch (_) {}
    await auth.createUser({uid,email:`${uid}@example.com`,emailVerified:uid !== 'unverified'});
    await auth.setCustomUserClaims(uid,{admin:uid === 'owner'});
    const access = {role:uid === 'owner' ? 'admin' : 'user',status:'active'};
    await rtdb.ref(`access/${uid}`).set(access);
    await db.doc(`access/${uid}`).set(access);
  }
  await db.doc('admin_settings/owner').set({uid:'owner'});
});
after(async()=>{if(app) await require('firebase-admin/app').deleteApp(app);});
const run = (data, uid='owner', admin=true) => action.run({auth:{uid,token:{admin,email_verified:true}},data});
const integration = (name, fn) => test(name,{skip:!enabled},fn);
integration('callable rejects regular users and forged/stale admin requests',async()=>{
  await assert.rejects(run({action:'listUsers'},'member',false),{code:'permission-denied'});
  await assert.rejects(run({action:'listUsers'},'member',true),{code:'permission-denied'});
  const result = await run({action:'listUsers'});
  assert.ok(result.users.some(u=>u.uid === 'member'));
});
integration('access changes preserve owner and self and require verified administrators',async()=>{
  await assert.rejects(run({action:'setAccess',uid:'owner',role:'user',status:'active'}),{code:'failed-precondition'});
  await assert.rejects(run({action:'setAccess',uid:'unverified',role:'admin',status:'active'}),{code:'failed-precondition'});
});
integration('promotion suspension and restore update Auth and both database access records',async()=>{
  await run({action:'setAccess',uid:'member',role:'admin',status:'active'});
  assert.equal((await auth.getUser('member')).customClaims.admin,true);
  assert.equal((await rtdb.ref('access/member').get()).val().role,'admin');
  assert.equal((await db.doc('access/member').get()).data().role,'admin');
  await run({action:'setAccess',uid:'member',role:'user',status:'suspended'});
  assert.equal((await auth.getUser('member')).disabled,true);
  assert.equal((await rtdb.ref('access/member').get()).val().status,'suspended');
  await assert.rejects(run({action:'listUsers'},'member'),{code:'permission-denied'});
  await run({action:'setAccess',uid:'member',role:'user',status:'active'});
  assert.equal((await auth.getUser('member')).disabled,false);
});
integration('review updates both stores and only approved blocked reports become hazards',async()=>{
  const report = {id:'review',uid:'member',status:'NOTPASSABLE',lat:16.2,lng:120.3,road:'Test road',note:'Flooded'};
  await rtdb.ref('reports/review').set(report);
  await assert.rejects(run({action:'reportHazard',id:'review'}),{code:'failed-precondition'});
  await run({action:'moderateReport',id:'review',reviewStatus:'approved',note:'Checked'});
  assert.equal((await db.doc('reports/review').get()).data().reviewStatus,'approved');
  await run({action:'reportHazard',id:'review'});
  assert.equal((await rtdb.ref('sites/report_review').get()).val().status,'CRITICAL');
});
integration('account updates reject an active operation lock without deleting it',async()=>{
  const lock=db.doc('admin_locks/access_member');
  await lock.set({operation:'another-admin',expiresAt:Date.now()+60000});
  await assert.rejects(run({action:'setAccess',uid:'member',role:'user',status:'active'}),{code:'aborted'});
  assert.equal((await lock.get()).data().operation,'another-admin');
  await lock.set({operation:'expired',expiresAt:Date.now()-1000});
  await run({action:'setAccess',uid:'member',role:'user',status:'active'});
  assert.equal((await lock.get()).exists,false);
});
integration('hazard edits clear legacy status aliases and reject invalid locations',async()=>{
  await rtdb.ref('sites/old').set({floodLevel:'CRITICAL',lat:16,lng:120});
  await run({action:'saveHazard',id:'old',name:'Resolved site',lat:16,lng:120,status:'NORMAL'});
  const site=(await rtdb.ref('sites/old').get()).val();
  assert.equal(site.status,'NORMAL'); assert.equal(site.floodLevel,undefined);
  await assert.rejects(run({action:'saveHazard',name:'Invalid',lat:999,lng:120,status:'CRITICAL'}),{code:'invalid-argument'});
});
integration('advisories publish and archive and operations leave audit records',async()=>{
  const result = await run({action:'publishAdvisory',title:'Test advisory',message:'Use alternate roads',severity:'warning'});
  assert.equal((await db.doc(`advisories/${result.id}`).get()).data().active,true);
  await run({action:'archiveAdvisory',id:result.id});
  assert.equal((await db.doc(`advisories/${result.id}`).get()).data().active,false);
  const logs=await db.collection('admin_audit').get();
  assert.ok(logs.docs.some(d=>d.data().result==='success'));
  assert.ok(logs.docs.some(d=>d.data().result==='failed'));
});
