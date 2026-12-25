// node --test tests/   Rules checks plus bots that play whole games to keep the balance honest.
import test from 'node:test'; import assert from 'node:assert/strict';
import { Sim, freshState, mulberry } from '../js/sim/sim.js';
import { SPECIES, SP, STAGES, TOOLS, PEOPLE, FOLDS, THROWS } from '../js/sim/data.js';

const YEAR_SECONDS = 10;                                  // the "Steward" pace
import { SECOND_YIELD } from '../js/sim/sim.js';
const GATHER = s => ({ wood: SECOND_YIELD.wood * s.axePower, pitch: SECOND_YIELD.pitch * s.gatherPower, grain: SECOND_YIELD.grain * s.gatherPower, cord: SECOND_YIELD.cord * s.gatherPower });
// A bot with rough, stated costs in seconds for each thing a player does.
export function play(seed, skill = 1, passive = false) {
  const sim = new Sim(freshState(seed)), r = mulberry(seed + 7), s = sim.s;
  const wait = sec => { let y = sec / YEAR_SECONDS; while (y > 0 && s.phase === 'years') { const d = Math.min(y, .25); sim.step(d); y -= d; for (const e of sim.drain()) if (e.type === 'raid') { const t = passive ? 1 : .25; sim.steal((e.n + e.giant * 3) * 6 * t); } } };
  const DIST = { meadow:40, forest:60, savannah:88, desert:90, mountain:88, wetland:80, jungle:90 };
  const travel = m => wait(m / sim.walkSpeed / Math.min(1, skill));
  const gather = (k, want) => { travel({ wood:55, pitch:85, grain:40, cord:70 }[k]); let g = 0; while (g < want && s.phase === 'years') { const q = GATHER(sim)[k] * skill; sim.gain(k, q); g += q; wait(1); } travel({ wood:55, pitch:85, grain:30, cord:70 }[k]); };
  if (passive) { while (s.phase === 'years') wait(5); return sim; }
  let guard = 0, traps = [], lastTrade = 0;
  const useful = () => { const m = sim.missing().filter(k => k.tier <= 3 && sim.canHouse(k.id)); return m[(r() * m.length) | 0]; };
  while (s.phase === 'years' && guard++ < 5000) {
    if (sim.year > 118) { const J = { japheth: s.ark.stage < 7 ? 'wood' : 'pitch', shem: 'build', ham: s.ark.stage < 7 ? 'pitch' : 'grain' }; Object.assign(s.jobs, J); }
    if (s.year - lastTrade > 14 * (2 - skill)) {                     // visit the traders once per set of offers
      lastTrade = s.year; travel(80); s.offers.jabal.forEach((o, i) => { if (o.kind === 'beast' && !sim.count(o.id, o.x)) sim.trade('jabal', i); });
      if (sim.caravanHere) { travel(20); s.offers.caravan.forEach((o, i) => { if (o.kind === 'beast' && !sim.count(o.id, o.x)) sim.trade('caravan', i); }); } continue;
    }
    if (s.res.grain < 20 + sim.feedNeed() * 6) { gather('grain', 60 * sim.gatherPower); continue; }
    const up = ['axe', 'rope', 'sickle', 'net', 'sandals'].filter(t => s.tools[t] < 3).find(t => sim.can(sim.priced(TOOLS[t].cost[s.tools[t]])));
    if (up && r() < .7) { travel(90); sim.upgrade(up); travel(60); continue; }
    if (sim.kinds >= [8, 16, 24, 30][s.fold] - 1 && s.fold < 3) { if (sim.upgradeFold()) wait(4); else gather('wood', FOLDS[s.fold + 1].cost.wood); if (s.res.cord < 20) gather('cord', 20); continue; }
    const need = sim.buildNeeds(), miss = sim.missing();
    const animalsBehind = sim.pairs / 30 < sim.year / 185, arkBehind = sim.arkProgress < sim.year / 180;
    if (need && arkBehind && !(animalsBehind && r() < .55)) {
      if (s.res[need.k] < Math.min(need.need, 45)) gather(need.k, Math.min(need.need, 70 * sim.axePower));
      travel(20); let n = 0; while (sim.build(SECOND_YIELD.build * sim.axePower * skill) > 0 && n++ < 40) wait(1);
      continue;
    }
    if (s.faith < Math.min(85, sim.year * .5)) { travel(30); wait(6); sim.pray(6); continue; }
    if (s.res.cord < 10) { gather('cord', 24); continue; }
    if (miss.length) {
      const by = {}; miss.forEach(k => (by[k.biome] = by[k.biome] || []).push(k));
      const b = Object.keys(by)[(r() * Object.keys(by).length) | 0]; travel(DIST[b]);
      let lead = [];
      traps = traps.filter(t => { if (s.year < t || lead.length >= sim.ropeCap) return true; const k = useful(); if (k) { wait(4); lead.push([k.id, sim.count(k.id, 1) ? 0 : 1]); } return false; });
      while (traps.length < 2 && s.res.cord > 8 && s.res.grain > 20) { s.res.cord -= 3; s.res.grain -= 5; traps.push(s.year + 3 + r() * 4); wait(1); }
      for (const k of by[b].sort((a, c) => a.tier - c.tier)) for (const x of [1, 0]) {
        if (lead.length >= sim.ropeCap || sim.count(k.id, x) || !sim.canHouse(k.id)) continue;
        let hits = 0, tries = 0; wait(6 / skill);
        while (hits < THROWS[k.tier] && tries++ < 12 && s.res.cord >= 1) { s.res.cord--; wait(2.6); if (r() < .68 * skill) hits++; else if (k.temper !== 'calm' && r() < .3) break; }
        if (hits >= THROWS[k.tier]) lead.push([k.id, x]);
      }
      travel(DIST[b]); for (const [id, x] of lead) sim.addBeast(id, x);
    } else if (s.faith < 90) { wait(6); sim.pray(6); } else if (need) { gather(need.k, 60); let n = 0; while (sim.build(SECOND_YIELD.build * sim.axePower) > 0 && n++ < 60) wait(1); } else wait(3);
  }
  return sim;
}

test('a year of play leaves the calendar and genealogy right', () => {
  const s = new Sim(freshState(1)); const seen = []; while (s.s.phase === 'years') { s.step(.1); seen.push(...s.drain()); }
  assert.equal(s.year, 200);
  assert.deepEqual(seen.filter(e => e.type === 'arrive').map(e => e.p.id).sort(), PEOPLE.filter(p => p.arrive).map(p => p.id).sort());
  assert.equal(seen.filter(e => e.type === 'leave').length, 1);
  assert.equal(s.present().length + 1, 8, 'eight souls with Noah');
  assert.equal(seen.filter(e => e.type === 'seven').length, 1);
});
test('a fed pair never dies out; an unfed herd strays', () => {
  for (const sp of SPECIES) { const s = new Sim(freshState(5)); s.addBeast(sp.id, 1); s.addBeast(sp.id, 0); while (s.s.phase === 'years') { s.s.res.grain = 99; s.step(.5); } assert.ok(s.hasPair(sp.id), sp.id); assert.ok(s.count(sp.id) <= s.herdCap(sp.id) + 1); }
  const s = new Sim(freshState(5)); s.s.jobs.wife = 'wood'; for (const id of ['ox', 'horse', 'sheep']) { s.addBeast(id, 1); s.addBeast(id, 0); } s.s.res.grain = 0; for (let i = 0; i < 60; i++) s.step(.5); assert.ok(s.s.stats.lost > 0);
});
test('the ark uses exactly the listed materials and stops when they run out', () => {
  const s = new Sim(freshState(2)); s.s.res = { wood: 10, pitch: 0, grain: 0, cord: 0 };
  while (s.build(1) > 0); assert.ok(s.s.res.wood < 1e-3); assert.equal(s.s.ark.stage, 0);
  const tot = k => STAGES.reduce((a, x) => a + (x[k] || 0), 0); s.s.res = { wood: tot('wood') - 10, pitch: tot('pitch'), grain: tot('grain'), cord: 0 };
  while (s.build(1.7) > 0); assert.ok(s.arkDone); for (const k of ['wood', 'pitch', 'grain']) assert.ok(s.s.res[k] < 1e-3, k);
});
test('trades never spend the last pair and never go negative', () => {
  const s = new Sim(freshState(9)); s.addBeast('sheep', 1); s.addBeast('sheep', 0);
  assert.equal(s.can({ beasts: { id: 'sheep', n: 1 } }), false);
  for (let i = 0; i < 400; i++) { s.step(.45); s.gain('grain', 3); s.trade('jabal', i % 5); s.trade('caravan', i % 5); for (const k in s.s.res) assert.ok(s.s.res[k] >= -1e-6); }
  assert.ok(s.hasPair('sheep'));
});
test('saves round-trip', () => { const a = play(3); const b = new Sim(a.serialize()); assert.deepEqual(b.serialize(), a.serialize()); });
test('grace fills gaps only as far as faith allows', () => { const s = new Sim(freshState(1)); s.s.faith = 40; const m = s.applyGrace(); assert.equal(m.length, 2); assert.equal(s.pairs, 2); });
test('balance: attentive play wins, idling does not', () => {
  const run = (sk, p) => { let sea = 0, k = 0, full = 0, prog = 0; for (let i = 0; i < 40; i++) { const s = play(100 + i, sk, p); sea += s.arkSeaworthy; prog += s.arkProgress; k += s.pairs; s.applyGrace(); full += s.result().all && s.arkDone; } return { sea: sea / 40, kinds: k / 40, full: full / 40, ark: +(prog / 40).toFixed(2) }; };
  const good = run(1), ok = run(.75), weak = run(.5), idle = run(1, true);
  console.log({ good, ok, weak, idle });
  assert.ok(good.full >= .6 && good.sea >= .95); assert.ok(weak.full < good.full); assert.ok(idle.sea === 0);
});
