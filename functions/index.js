const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { getDatabase } = require('firebase-admin/database');
const v = require('./validation');
initializeApp();

exports.adminAction = onCall({ region: 'us-central1', maxInstances: 3, timeoutSeconds: 60 }, async (request) => {
  if (!request.auth || request.auth.token.admin !== true || request.auth.token.email_verified !== true) {
    throw new HttpsError('permission-denied', 'Administrator access is required.');
  }
  const auth = getAuth(), db = getFirestore(), rtdb = getDatabase();
  const actor = await auth.getUser(request.auth.uid);
  const actorAccess = (await rtdb.ref(`access/${actor.uid}`).get()).val();
  if (actor.disabled || actor.customClaims?.admin !== true || actorAccess?.role !== 'admin' || actorAccess?.status !== 'active') {
    throw new HttpsError('permission-denied', 'Administrator access has been revoked.');
  }
  const data = request.data || {};
  const action = v.choice(data.action, ['listUsers', 'setAccess', 'moderateReport', 'saveHazard', 'publishAdvisory', 'archiveAdvisory', 'reportHazard'], 'action');
  if (action === 'listUsers') {
    const page = await auth.listUsers(50, data.pageToken ? v.text(data.pageToken, 'page token', 4096) : undefined);
    return { users: page.users.map(u => ({ uid: u.uid, email: u.email || '', displayName: u.displayName || '', role: u.customClaims?.admin === true ? 'admin' : 'user', status: u.disabled ? 'suspended' : 'active', emailVerified: u.emailVerified, createdAt: u.metadata.creationTime, lastSignIn: u.metadata.lastSignInTime || '' })), nextPageToken: page.pageToken || null };
  }
  const audit = db.collection('admin_audit').doc();
  await audit.set({ actorUid: actor.uid, actorEmail: actor.email || '', action, target: String(data.uid || data.id || 'new').slice(0,128), result: 'pending', createdAt: FieldValue.serverTimestamp() });
  let heldLock;
  try {
    let result = {};
    if (action === 'setAccess') {
      const uid = v.key(data.uid);
      const owner = (await db.doc('admin_settings/owner').get()).data()?.uid;
      if (!owner) throw new HttpsError('failed-precondition', 'Bootstrap the owner administrator first.');
      const access = v.accessChange(actor.uid, uid, owner, data);
      const lock = db.doc(`admin_locks/access_${uid}`);
      await db.runTransaction(async tx => {
        const previous = await tx.get(lock);
        if (previous.exists && previous.data().expiresAt > Date.now()) {
          throw new HttpsError('aborted', 'Another administrator is updating this account. Refresh and retry.');
        }
        tx.set(lock, {operation: audit.id, expiresAt: Date.now() + 120000});
      });
      heldLock = lock;
      const target = await auth.getUser(uid);
      if (access.role === 'admin' && !target.emailVerified) throw new HttpsError('failed-precondition', 'An administrator must verify their email first.');
      // Revoke database privileges before changing Auth; failed multi-service changes fail closed.
      const blocked = { role: 'user', status: 'suspended', updatedAt: Date.now() };
      await rtdb.ref(`access/${uid}`).set(blocked);
      await db.doc(`access/${uid}`).set(blocked);
      await auth.updateUser(uid, { disabled: access.status === 'suspended' });
      await auth.setCustomUserClaims(uid, { ...target.customClaims, admin: access.role === 'admin' });
      await auth.revokeRefreshTokens(uid);
      const finalAccess = { ...access, updatedAt: Date.now() };
      await db.doc(`users/${uid}`).set(finalAccess, { merge: true });
      await db.doc(`access/${uid}`).set(finalAccess);
      await rtdb.ref(`access/${uid}`).set(finalAccess);
      result = { message: 'Account access updated. The member must sign in again.' };
    } else if (action === 'moderateReport') {
      const id = v.key(data.id);
      const report = (await rtdb.ref(`reports/${id}`).get()).val();
      if (!report) throw new HttpsError('not-found', 'Report no longer exists.');
      const moderation = { reviewStatus: v.choice(data.reviewStatus, ['approved', 'rejected', 'pending'], 'review status'), reviewNote: v.text(data.note, 'review note', 1000, true), reviewedBy: actor.uid, reviewedAt: Date.now() };
      await rtdb.ref(`reports/${id}`).update(moderation);
      await db.doc(`reports/${id}`).set({ ...report, ...moderation }, { merge: true });
    } else if (action === 'saveHazard' || action === 'reportHazard') {
      let id, hazard;
      if (action === 'reportHazard') {
        const reportId = v.key(data.id);
        const report = (await rtdb.ref(`reports/${reportId}`).get()).val();
        if (!report || report.reviewStatus !== 'approved' || report.status !== 'NOTPASSABLE') throw new HttpsError('failed-precondition', 'Approve a Not Passable report before publishing it as a hazard.');
        id = `report_${reportId}`;
        hazard = { name: report.road || 'Community-reported hazard', lat: v.coordinate(report.lat,90), lng: v.coordinate(report.lng,180), status: 'CRITICAL', note: report.note || '', sourceReportId: reportId };
      } else {
        id = data.id ? v.key(data.id) : rtdb.ref('sites').push().key;
        hazard = { name: v.text(data.name, 'name'), lat: v.coordinate(data.lat,90), lng: v.coordinate(data.lng,180), status: v.choice(data.status, ['NORMAL','WARNING','CRITICAL'], 'hazard status'), note: v.text(data.note,'note',1000,true) };
      }
      const collection = action === 'saveHazard' ? v.choice(data.collection || 'sites', ['sites','segments'], 'collection') : 'sites';
      if (collection === 'segments') hazard.status = { NORMAL: 'GREEN', WARNING: 'YELLOW', CRITICAL: 'RED' }[hazard.status];
      // Clear legacy status aliases so the map uses the reviewed status.
      await rtdb.ref(`${collection}/${id}`).update({ ...hazard, floodLevel: null, flood_status: null, level: null, updatedBy: actor.uid, updatedAt: Date.now() });
      result = { id };
    } else if (action === 'publishAdvisory') {
      const id = data.id ? v.key(data.id) : db.collection('advisories').doc().id;
      await db.doc(`advisories/${id}`).set({ title: v.text(data.title,'title',120), message: v.text(data.message,'message',2000), severity: v.choice(data.severity,['info','warning','critical'],'severity'), active: true, updatedBy: actor.uid, updatedAt: FieldValue.serverTimestamp() });
      result = { id };
    } else if (action === 'archiveAdvisory') {
      await db.doc(`advisories/${v.key(data.id)}`).update({ active: false, updatedBy: actor.uid, updatedAt: FieldValue.serverTimestamp() });
    }
    const changes = {};
    for (const field of ['role','status','reviewStatus','severity','collection']) {
      if (data[field] !== undefined) changes[field] = data[field];
    }
    await audit.update({ result: 'success', ...(result.id ? {target:result.id} : {}), changes, completedAt: FieldValue.serverTimestamp() });
    return result;
  } catch (error) {
    await audit.update({ result: 'failed', errorCode: error.code || 'internal', completedAt: FieldValue.serverTimestamp() });
    if (error instanceof HttpsError) throw error;
    console.error('Admin action failed', { action, auditId: audit.id, code: error.code });
    throw new HttpsError('internal', 'The operation did not finish. Review the current record before retrying.');
  } finally {
    if (heldLock) {
      await db.runTransaction(async tx => {
        const lock = await tx.get(heldLock);
        if (lock.data()?.operation === audit.id) tx.delete(heldLock);
      }).catch(() => console.error('Access lock will expire', {auditId:audit.id}));
    }
  }
});
