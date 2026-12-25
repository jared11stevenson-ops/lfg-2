import test from 'node:test'; import assert from 'node:assert/strict';
import { Match } from '../src/sim/match.js'; import { TEAMS } from '../src/sim/teams.js'; import { FIELD, PULL } from '../src/sim/config.js';

const lineup = (seed, pullTeam, wind) => { const m = new Match({ teams: [TEAMS[seed % 8], TEAMS[(seed + 3) % 8]], userTeam: 0, seed, wind, difficulty: 'club' }); m.pullTeam = pullTeam; m.setupPoint(); return m; };
const fly = m => { let end = null, brick = false; m.on(e => { if (e.type === 'brick') brick = true; if ((e.type === 'ground' || e.type === 'catch') && !end) end = { x: m.disc.x, z: m.disc.z, type: e.type, p: e.p }; }); let n = 0; while (!end && n++ < 60 * 20) m.step(); return { ...end, brick }; };

test('a throw-off lands where it is aimed, in still air and in wind', () => {
  for (const wind of [{ x: 0, z: 0 }, { x: 3, z: 1 }, { x: -3, z: 1 }]) for (const d of [PULL.near + 6, PULL.plain, PULL.far]) for (const x of [-12, 0, 12]) {
    const m = lineup(3, 0, wind), h = m.disc.holder, dir = m.dir[0], z = h.z + dir * d, type = m.pullSide(h), bend = PULL.bend * (type === 'forehand' ? -1 : 1), sol = m.solve(h, { x, z }, type, bend, PULL.loft, PULL.catchH); assert.ok(sol.err < 1.2, `no answer for ${d} m at x ${x}: ${sol.err}`);
    m.throwDisc(h, { target: { x, z }, type, bend, loft: PULL.loft, catchH: PULL.catchH, pull: true, noise: 0 }); for (let i = 0; i < 12; i++) m.step(); const P = m.disc.path, L = P[P.length - 1];
    assert.ok(Math.hypot(L.x - x, L.z - z) < 3.5, `aimed ${x},${z.toFixed(0)} but lands ${L.x.toFixed(1)},${L.z.toFixed(1)}`); assert.ok(Math.abs(L.z) < FIELD.halfL + 1);
  }
});
test('computer throw-offs are deep and stay in play', () => { let deep = 0, out = 0; for (let s = 1; s <= 24; s++) { const m = lineup(s, 1, { x: 1, z: 1 }), r = fly(m), k = r.z * m.dir[1]; if (r.brick) out++; if (k > 22) deep++; } assert.ok(deep >= 20, `only ${deep} of 24 were deep`); assert.ok(out <= 3, `${out} went out`); });
test('the player nearest the landing spot is the one you control', () => { const m = lineup(5, 1, { x: 0, z: 0 }); let n = 0; while (m.disc.state !== 'air' && n++ < 900) m.step(); const L = m.disc.path.at(-1), me = m.ctl, d = p => Math.hypot(p.x - L.x, p.z - L.z); assert.equal(me.team, 0); assert.ok(m.squads[0].every(p => d(p) >= d(me) - 1e-6)); const r = fly(m); assert.equal(m.squads[0].includes(r.p) || r.type === 'ground', true); });
test('nobody can dive at a throw-off', () => { const m = lineup(5, 1, { x: 0, z: 0 }); let n = 0; while (m.disc.state !== 'air' && n++ < 900) m.step(); m.bid(m.ctl); assert.notEqual(m.ctl.act, 'layout'); });
