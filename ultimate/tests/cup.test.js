import test from 'node:test'; import assert from 'node:assert/strict';
import { ROUNDS, create, opponent, record } from '../src/cup.js';

test('three wins take the cup', () => { for (let me = 0; me < 8; me++) { let c = create(me, me * 31 + 1); const met = new Set(); for (const R of ROUNDS) { const o = opponent(c); assert.notEqual(o, me); assert.ok(!met.has(o)); met.add(o); c = record(c, [R.target, 1]); } assert.ok(c.done && c.won); assert.equal(c.ties.flat().length, 7); assert.ok(c.ties.flat().every(t => t.s && t.s[0] !== t.s[1])); } });
test('a loss ends it', () => { const c = record(create(2, 5), [1, 3]); assert.ok(c.done && !c.won); assert.equal(record(c, [3, 0]), c); });
test('state survives JSON', () => { const c = record(create(4, 8), [3, 2]); assert.deepEqual(record(JSON.parse(JSON.stringify(c)), [5, 0]), record(c, [5, 0])); });
