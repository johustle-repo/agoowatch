// Trusted operator tool. Never include Admin SDK credentials in the Flutter app.
// node scripts/bootstrap-admin.js --project agoowatch --email owner@example.com
// Use Application Default Credentials, or --firebase-cli with an existing CLI login.
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { getDatabase } = require('firebase-admin/database');
const path = require('node:path');
function arg(name) { const i = process.argv.indexOf(name); return i < 0 ? undefined : process.argv[i+1]; }
async function main() {
  const projectId = arg('--project'), email = arg('--email');
  if (!projectId || (!email && !process.argv.includes('--inspect'))) throw new Error('--project and --email are required.');
  let credential = applicationDefault();
  let firestoreCredentials;
  if (process.argv.includes('--firebase-cli')) {
    const cliAuth = require(path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib/auth'));
    const account = cliAuth.getGlobalDefaultAccount();
    if (!account) throw new Error('Sign in with firebase login first.');
    const cliApi = require(path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib/api'));
    firestoreCredentials = {type:'authorized_user',client_id:cliApi.clientId(),client_secret:cliApi.clientSecret(),refresh_token:account.tokens.refresh_token};
    credential = { getAccessToken: async () => {
      const token = await cliAuth.getAccessToken(account.tokens.refresh_token, ['https://www.googleapis.com/auth/cloud-platform','https://www.googleapis.com/auth/firebase','https://www.googleapis.com/auth/userinfo.email']);
      return { access_token: token.access_token, expires_in: 3600 };
    }};
  }
  initializeApp({ projectId, credential, databaseURL: `https://${projectId}-default-rtdb.firebaseio.com` });
  if (process.argv.includes('--inspect')) {
    const token = await credential.getAccessToken();
    const billing = await fetch(`https://cloudbilling.googleapis.com/v1/projects/${projectId}/billingInfo`, {headers:{Authorization:`Bearer ${token.access_token}`}});
    const info = await billing.json();
    console.log(JSON.stringify({billingEnabled:info.billingEnabled, billingCheckStatus:billing.status}));
    const rules = await fetch(`https://${projectId}-default-rtdb.firebaseio.com/.settings/rules.json`, {headers:{Authorization:`Bearer ${token.access_token}`}});
    const current = await rules.json();
    if (rules.ok) {
      const fs = require('node:fs');
      fs.mkdirSync('../build/admin-backup', {recursive:true});
      fs.writeFileSync('../build/admin-backup/database.rules.before.json', JSON.stringify(current,null,2));
      console.log('Existing database rules backed up under build/admin-backup.');
      console.log(JSON.stringify({rootRead:current.rules?.['.read'],rootWrite:current.rules?.['.write'],configuredPaths:Object.keys(current.rules || {}).filter(k=>!k.startsWith('.'))}));
    }
    return;
  }
  const auth = getAuth(), db = firestoreCredentials
    ? new (require('@google-cloud/firestore').Firestore)({projectId,credentials:firestoreCredentials,preferRest:true})
    : getFirestore(), rtdb = getDatabase();
  const user = await auth.getUserByEmail(email);
  if (!user.emailVerified || user.disabled) throw new Error('The first administrator must be an active account with a verified email.');
  const ownerRef = db.doc('admin_settings/owner');
  await db.runTransaction(async tx => {
    const owner = await tx.get(ownerRef);
    if (owner.exists && owner.data().uid !== user.uid) throw new Error('A different owner administrator is already configured.');
    tx.set(ownerRef, {uid:user.uid,email:user.email}, {merge:true});
  });
  await auth.setCustomUserClaims(user.uid, {...user.customClaims,admin:true});
  const access = {role:'admin',status:'active',updatedAt:Date.now()};
  await db.doc(`access/${user.uid}`).set(access);
  await rtdb.ref(`access/${user.uid}`).set(access);
  await db.doc(`users/${user.uid}`).set({...access,uid:user.uid,email:user.email,displayName:user.displayName || ''},{merge:true});
  await db.collection('admin_audit').add({action:'bootstrapAdmin',actorEmail:user.email,actorUid:user.uid,target:user.uid,result:'success',createdAt:FieldValue.serverTimestamp()});
  console.log(`Administrator configured for ${user.email}. Sign out and sign in again to refresh access.`);
}
main().catch(error => { console.error(error.message); process.exitCode=1; }).finally(() => process.exit(process.exitCode || 0));
