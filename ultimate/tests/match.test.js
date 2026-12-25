import test from 'node:test'; import assert from 'node:assert/strict';
import { Match } from '../src/sim/match.js'; import { TEAMS } from '../src/sim/teams.js'; import { inEndzone } from '../src/sim/config.js';

function play(seed, difficulty, extra = {}) {
  const m = new Match({ teams: [TEAMS[seed % 8], TEAMS[(seed + 3) % 8]], userTeam: -1, difficulty, seed, target: 3, wind: { x: 1.5, z: -1 }, ...extra }), log = []; let pull = null;
  // Ends are swapped before the goal event goes out, hence the minus sign.
  m.on(e => { log.push(e.type); if (e.type === 'lineup') pull = e.pullTeam; if (e.type === 'goal') { assert.ok(inEndzone(e.p.x, e.p.z, -m.dir[e.team]), 'goal caught outside the end zone'); m.lastGoal = e.team; } });
  let n = 0; for (; m.phase !== 'end' && n < 60 * 60 * 40; n++) {
    m.step(); if (m.phase === 'goal' && m.phaseT > 2) { const t = m.lastGoal; m.nextPoint(); if (m.phase === 'lineup') assert.equal(pull, t, 'the scoring team pulls'); }
    for (const p of m.players) assert.ok(Number.isFinite(p.x + p.y + p.z + p.face)); assert.ok(Number.isFinite(m.disc.x + m.disc.y + m.disc.z)); assert.ok(m.stall <= 10.1);
  }
  return { m, log };
}
for (const d of ['rookie', 'club', 'elite']) for (const seed of [1, 2, 3]) test(`${d} match, seed ${seed}, finishes`, () => {
  const { m, log } = play(seed, d); assert.equal(m.phase, 'end'); assert.equal(m.score[m.winner], 3); assert.ok(m.score[1 - m.winner] < 3); assert.ok(!log.includes('reset'), 'watchdog had to step in');
});
test('the same seed plays the same match', () => { const a = play(9, 'club', { gust: .3, rain: true }), b = play(9, 'club', { gust: .3, rain: true }); assert.deepEqual(a.m.score, b.m.score); assert.deepEqual(a.log, b.log); });
test('holding the disc for ten seconds is a turnover', () => {
  // Nobody presses anything for the user, so the first time they hold it they are stalled out.
  let seen = 0;
  for (const seed of [4, 5, 6, 7]) { const m = new Match({ teams: [TEAMS[0], TEAMS[1]], userTeam: 0, seed }); m.pullTeam = 1; m.setupPoint(); let was = -1; m.on(e => { if (e.type === 'stalled') { seen++; was = m.offense; } if (e.type === 'turnover' && e.kind === 'stall') assert.equal(m.offense, 1 - was); }); for (let i = 0; i < 60 * 40; i++) m.step(); }
  assert.ok(seen >= 3, `stalled ${seen} times`);
});
