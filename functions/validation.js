const { HttpsError } = require('firebase-functions/v2/https');
function text(value, field, max = 200, optional = false) {
  if (optional && (value === undefined || value === null)) return '';
  if (typeof value !== 'string' || (!optional && !value.trim()) || value.length > max) {
    throw new HttpsError('invalid-argument', `Invalid ${field}.`);
  }
  return value.trim();
}
function choice(value, allowed, field) {
  if (!allowed.includes(value)) throw new HttpsError('invalid-argument', `Invalid ${field}.`);
  return value;
}
function key(value) {
  const result = text(value, 'record ID', 128);
  if (/[.#$\[\]/]/.test(result)) throw new HttpsError('invalid-argument', 'Invalid record ID.');
  return result;
}
function coordinate(value, bound) {
  if (typeof value !== 'number' || !Number.isFinite(value) || Math.abs(value) > bound) {
    throw new HttpsError('invalid-argument', 'Invalid coordinates.');
  }
  return value;
}
function accessChange(actor, target, protectedUid, data) {
  if (actor === target || target === protectedUid) {
    throw new HttpsError('failed-precondition', 'Your own account and the owner administrator are protected.');
  }
  return {
    role: choice(data.role, ['user', 'admin'], 'role'),
    status: choice(data.status, ['active', 'suspended'], 'account status'),
  };
}
module.exports = { text, choice, key, coordinate, accessChange };
