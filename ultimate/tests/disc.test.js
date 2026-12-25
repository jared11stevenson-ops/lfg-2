import test from 'node:test'; import assert from 'node:assert/strict';
import { solveThrow, solutionPath } from '../src/sim/disc.js';
import { CATCH_H } from '../src/sim/config.js';

const from = { x: 0, y: 1, z: 0 };
const miss = (path, to) => Math.min(...path.map(p => Math.hypot(p.x - to.x, p.y - CATCH_H, p.z - to.z)));
for (const type of ['backhand', 'forehand', 'hammer']) for (const dist of [8, 18, 30, 45]) test(`${type} at ${dist} m reaches its target`, () => {
  const to = { x: 5, z: dist }, wind = { x: 2, z: -1 }, sol = solveThrow({ from, to, type, wind, bend: type === 'hammer' ? .3 : 0 });
  assert.ok(miss(solutionPath(sol, wind), to) < 1.2, `missed by ${miss(solutionPath(sol, wind), to).toFixed(2)} m`);
});
test('bend curves the flight to the matching side', () => {
  const side = bend => { const p = solutionPath(solveThrow({ from, to: { x: 0, z: 25 }, bend }), { x: 0, z: 0 }); return p[(p.length / 2) | 0].x; };
  assert.ok(Math.sign(side(.8)) !== Math.sign(side(-.8)) && Math.abs(side(.8) - side(-.8)) > 1);
});
