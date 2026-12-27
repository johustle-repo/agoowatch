const { test } = require('node:test');
const assert = require('node:assert/strict');
const v = require('../validation');
test('self-demotion and owner changes are blocked', () => {
  assert.throws(()=>v.accessChange('a','a','owner',{role:'user',status:'active'}));
  assert.throws(()=>v.accessChange('a','owner','owner',{role:'user',status:'suspended'}));
  assert.deepEqual(v.accessChange('owner','member','owner',{role:'admin',status:'active'}),{role:'admin',status:'active'});
});
test('invalid privileges and states are rejected', () => {
  assert.throws(()=>v.accessChange('owner','member','owner',{role:'superadmin',status:'active'}));
  assert.throws(()=>v.accessChange('owner','member','owner',{role:'user',status:'anything'}));
});
test('hazard coordinates cannot be missing, strings, infinite, or out of range', () => {
  for (const value of [null,undefined,'16',Infinity,NaN,91,-91]) assert.throws(()=>v.coordinate(value,90));
  assert.equal(v.coordinate(16.3,90),16.3);
  assert.equal(v.coordinate(0,180),0);
});
test('record IDs cannot escape their database path', () => {
  for (const id of ['../access','a/b','a.b','a#b','a$b','a[b]','']) assert.throws(()=>v.key(id));
  assert.equal(v.key('-sample123'),'-sample123');
});
test('required text and field lengths are enforced', () => {
  assert.throws(()=>v.text(' ','title'));
  assert.throws(()=>v.text('a'.repeat(121),'title',120));
  assert.equal(v.text(undefined,'note',1000,true),'');
});
