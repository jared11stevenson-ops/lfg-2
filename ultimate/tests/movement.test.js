import test from 'node:test'; import assert from 'node:assert/strict';
import { Match } from '../src/sim/match.js'; import { TEAMS } from '../src/sim/teams.js'; import { launch } from '../src/sim/disc.js'; import { predict } from '../src/sim/disc.js';

const setup = () => { const m = new Match({ teams: [TEAMS[0], TEAMS[1]], userTeam: 0, seed: 3 }); m.phase = 'live'; m.disc.state = 'ground'; m.disc.holder = null; const p = m.squads[0][4]; m.ctl = p; Object.assign(p, { x: 0, z: 0, vx: 0, vz: 0, faceTo: null, sprint: true, stamina: 1 }); return { m, p }; };
const run = (m, p, x, z, t) => { let s = 0; for (let i = 0; i < t * 60; i++) { p.mx = x; p.mz = z; m.move(p, 1 / 60); s = Math.max(s, p.speed); } return s; };

test('the first step is explosive and top speed is human', () => { const { m, p } = setup(); run(m, p, 0, 1, .5); assert.ok(p.speed > 4, `only ${p.speed.toFixed(1)} m/s after half a second`); const top = run(m, p, 0, 1, 3); assert.ok(top > 7 && top < 9, `top speed ${top}`); });
test('a sharp cut plants a foot, a gentle turn does not', () => {
  const { m, p } = setup(), planted = []; m.on(e => e.type === 'plant' && planted.push(e)); run(m, p, 0, 1, 1.5); run(m, p, .4, .9, .5); assert.equal(planted.length, 0); assert.ok(p.speed > 6);
  run(m, p, 0, -1, .75); assert.equal(planted.length, 1); assert.ok(p.vz < -2.5, `still moving at ${p.vz.toFixed(1)}`);
});
test('a dive pressed early waits for the disc, then goes', () => {
  const { m, p } = setup(), d = m.disc; Object.assign(p, { vz: 5 }); launch({ x: 0, y: 1.1, z: 22 }, Math.PI, .06, 14, 0, 'backhand', .3, d); Object.assign(d, { state: 'air', pathT: 0, path: predict(d, m.wind), throwInfo: { by: m.squads[1][0], at: -1, from: { x: 0, z: 22 }, type: 'backhand' } });
  m.offense = 1; const best = m.play(p); assert.ok(best.dt > .5, `disc arrives in ${best.dt}`); m.bid(p); assert.equal(p.act, null); assert.ok(p.diveAt > m.time);
  m.applyUser(0); assert.equal(p.act, null); m.time = p.diveAt + .001; m.applyUser(0); assert.equal(p.act, 'layout');
});
test('next to the thrower the same button blocks', () => { const { m, p } = setup(), h = m.squads[1][0]; Object.assign(h, { x: 0, z: 1.6 }); m.disc.holder = h; m.disc.state = 'held'; assert.equal(m.verb(p), 'block'); m.bid(p); assert.equal(p.act, 'block'); });
test('the thrower can step round the mark but stays inside a step', () => { const { m, p } = setup(); m.disc.holder = p; m.disc.state = 'held'; Object.assign(m.input, { mx: 1, mz: 0 }); for (let i = 0; i < 120; i++) m.applyUser(1 / 60); assert.ok(p.stepX > .7 && p.stepX < .9); assert.equal(p.x, 0); });
