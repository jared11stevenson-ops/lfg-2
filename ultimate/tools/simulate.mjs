// Headless AI-vs-AI matches with aggregate stats. Usage: node tools/simulate.mjs [games] [difficulty]
import { Match } from '../src/sim/match.js';
import { TEAMS } from '../src/sim/teams.js';
const N = +(process.argv[2] || 20), diff = process.argv[3] || 'club';
let last; const c = {}, add = (k, v = 1) => (c[k] = (c[k] || 0) + v); let steps = 0, t0 = performance.now(), wins = [0, 0];
for (let g = 0; g < N; g++) {
  const m = new Match({ teams: [TEAMS[g % 8], TEAMS[(g * 3 + 1) % 8 === g % 8 ? (g + 1) % 8 : (g * 3 + 1) % 8]], userTeam: -1, difficulty: diff, seed: g + 1, target: 7, wind: { x: (g % 5) - 2, z: (g % 3) - 1 } });
  m.on(e => { add(e.type); if (e.type === 'turnover') add('to:' + e.kind); if (e.type === 'throw') { add('t:' + e.throwType); add(e.dist > 35 ? 'huck' : e.dist > 15 ? 'mid' : 'short'); add('dist', e.dist); last = e.dist > 35 ? 'huck' : e.dist > 15 ? 'mid' : 'short'; }
    if (e.type === 'catch' && !e.pull) { add('comp'); add('c:' + last); if (e.layout) add('c:layout'); if (e.sky) add('c:sky'); } if (e.type === 'goal') add('passes', e.p.match ? 0 : m.passes); if (e.type === 'block' && e.point) add('pointblock'); if (e.type==='reset') console.log('RESET g', g, m.disc.state, m.disc.holder?.id, m.disc.x, m.disc.z, m.disc.spot); });
  let n = 0; while (m.phase !== 'end' && n < 60 * 60 * 60) { m.step(); n++; if (m.phase === 'goal' && m.phaseT > 2) m.nextPoint();
    for (const p of m.players) if (!Number.isFinite(p.x + p.z + p.y + p.face)) throw new Error('NaN player'); if (!Number.isFinite(m.disc.x + m.disc.y)) throw new Error('NaN disc'); }
  steps += n; add('clock', m.clock); if (m.winner >= 0) wins[m.winner]++; else console.log('unfinished', m.score);
}
console.log(Object.entries(c).sort().map(([k, v]) => `${k}: ${(v / N).toFixed(1)}`).join('  '));
console.log('completion %', (c.comp / c.throw * 100).toFixed(1), 'huck%', (c['c:huck'] / c.huck * 100).toFixed(0), 'mid%', (c['c:mid'] / c.mid * 100).toFixed(0), 'short%', (c['c:short'] / c.short * 100).toFixed(0), 's/point', (c.clock / c.goal).toFixed(0), 'passes/goal', (c.passes / c.goal).toFixed(1), 'TO/point', (c.turnover / c.goal).toFixed(2), 'us/step', ((performance.now() - t0) * 1000 / steps).toFixed(0), wins);
