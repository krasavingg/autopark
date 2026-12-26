import test from 'node:test';
import assert from 'node:assert/strict';
import {ReactionLimiter} from '../src/reaction-limiter';
test('rolling two-per-minute reaction quota per account, with a 3s gap',()=>{
  const limiter=new ReactionLimiter();
  assert.equal(limiter.take('a',0),0);
  assert.equal(limiter.take('a',2999),1);
  assert.equal(limiter.take('a',3000),0);
  assert.equal(limiter.take('a',5999),54_001);
  assert.equal(limiter.take('a',59_999),1);
  assert.equal(limiter.take('b',59_999),0);
  assert.equal(limiter.take('a',60_000),0);
  assert.equal(limiter.take('a',62_999),1);
  assert.equal(limiter.take('a',63_000),0);
  assert.equal(limiter.take('a',63_001),56_999);
  limiter.prune(123_001);
  assert.equal(limiter.take('a',123_001),0);
});
