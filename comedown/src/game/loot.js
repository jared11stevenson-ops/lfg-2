// Finds: things that belonged to somebody, dropped in a street or kept in a back room. Nothing here is ever for sale for money, and no fight depends on getting one.
import { add, mul, sub, norm, quat, lerp, clamp } from '../math.js';
import { GEAR, SLOTS } from './gear.js';
const flat = (a, b) => Math.hypot(a[0] - b[0], a[2] - b[2]), pick = a => a[Math.random() * a.length | 0];
// A tier is a number of pips and a word. The colour only repeats it.
export const TIER = [{ n: 'Worn', c: '#b9a888', g: [1.1, 1, .8] }, { n: 'Sound', c: '#8fc7a0', g: [.5, 1.7, .8] }, { n: 'Fine', c: '#86b8e8', g: [.45, 1, 2.3] }, { n: 'Storied', c: '#f0b04a', g: [3, 1.5, .3] }];
// What a trait does is one multiplication (or one addition) on the numbers the fight already uses.
export const TRAITS = {
  heavy: { n: 'Heavy-handed', d: v => `Hits ${v}% harder`, k: 'dmg', v: .08, on: ['weapon', 'charm'] }, quick: { n: 'Quick', d: v => `Swings ${v}% faster`, k: 'rate', v: .05, on: ['weapon'] }, jar: { n: 'Jarring', d: v => `Breaks footing ${v}% sooner`, k: 'pz', v: .15, on: ['weapon'] },
  warm: { n: 'Warming', d: v => `${v}% more Nerve`, k: 'nerve', v: .15, on: ['weapon', 'armor', 'charm'] }, angry: { n: 'Bad-tempered', d: v => `Sees red ${v}% sooner`, k: 'heat', v: .2, on: ['weapon', 'charm'] }, grim: { n: 'Grim', d: () => 'Men talk sooner', k: 'ask', v: .012, add: 1, on: ['weapon', 'charm'] },
  thick: { n: 'Thick', d: v => `Blows cost ${v}% less`, k: 'def', v: -.06, on: ['armor'] }, light: { n: 'Light', d: v => `Runs ${v}% faster`, k: 'run', v: .035, on: ['armor'] }, loose: { n: 'Loose', d: v => `Dodges ${v}% further`, k: 'dodge', v: .06, on: ['armor'] }, brace: { n: 'Braced', d: v => `Guarding costs ${v}% less`, k: 'chip', v: -.15, on: ['armor'] }, dull: { n: 'Dull', d: v => `Shields lose him ${v}% sooner`, k: 'fade', v: .35, on: ['armor', 'gadget'] }, stubborn: { n: 'Stubborn', d: v => `Wins back ${v}% more of a hurt`, k: 'rally', v: .2, on: ['armor', 'charm'] },
  handy: { n: 'Handy', d: v => `Ready again ${v}% sooner`, k: 'gcd', v: -.22, on: ['gadget'] }, deep: { n: 'Deep', d: v => `${v === 1 ? 'One more use' : v + ' more uses'} a night`, k: 'uses', v: 1, add: 1, flat: 1, on: ['gadget'] },
  lucky: { n: 'Lucky', d: v => `${v}% more turns up`, k: 'luck', v: .15, on: ['charm', 'gadget'] }, thrifty: { n: 'Thrifty', d: v => `${v}% more marks`, k: 'coin', v: .2, on: ['charm'] }, patient: { n: 'Patient', d: v => `+${v} health for each man put down`, k: 'mend', v: 2, add: 1, on: ['charm'] },
};
// Who made it. Two or three of one maker's things at once do something extra.
export const MAKERS = {
  stair: { n: 'Third Stair', of: 'Made on the Third Stair, by people who carry things', two: ['Hits 8% harder', { dmg: 1.08 }], three: ['Breaks footing 25% sooner', { pz: 1.25 }] },
  slip: { n: 'Slipworks', of: 'Made in the Slipworks, out of something larger', two: ['Blows cost 8% less', { def: .92 }], three: ['Guarding costs 40% less', { chip: .6 }] },
  orchard: { n: 'Orchard', of: 'Made in the Night Orchard, and prayed over', two: ['+3 health for each man put down', { mend: 3 }], three: ['Wins back half as much again', { rally: 1.5 }] },
  lamp: { n: 'Lamplighter', of: 'Lamplighters\' stock. It has been up a great many ladders', two: ['25% more Nerve', { nerve: 1.25 }], three: ['Sees red 40% sooner', { heat: 1.4 }] },
};
const ADDS = new Set(['mend', 'ask', 'uses']);
// Things with a name. Each one came off somebody in particular.
export const STORIED = {
  hask: { k: 'weapon', b: 'hammer', n: 'The Second Bill', m: 'slip', tr: ['jar', 'heavy', 'warm'], d: 'Hask used it on meters. Then on people who asked about the meters.' }, brill: { k: 'armor', b: 'deck', n: 'Brill\'s Apron', m: 'slip', tr: ['thick', 'brace', 'stubborn'], d: 'Four hundred impound tickets, riveted flat.' }, vane: { k: 'weapon', b: 'baton', n: 'Order, Order', m: 'lamp', tr: ['quick', 'grim', 'warm'], d: 'The usher\'s. It has never once been used to keep order.' },
  salt: { k: 'weapon', b: 'knuckles', n: 'Salt\'s Good Hand', m: 'stair', tr: ['heavy', 'angry', 'quick'], d: 'Eight rivets. He told everybody it was nine.' }, toll: { k: 'gadget', b: 'bell', n: 'The Toll', m: 'lamp', tr: ['deep', 'handy', 'dull'], d: 'He rang it when you crossed his bridge. It was not his bridge.' }, rook: { k: 'armor', b: 'rig', n: 'Rook\'s Harness', m: 'stair', tr: ['light', 'loose', 'warm'], d: 'Built for going up walls and coming down with somebody else\'s things.' }, mercy: { k: 'weapon', b: 'rivet', n: 'Mercy', m: 'slip', tr: ['heavy', 'grim', 'warm'], d: 'The name is scratched on the barrel. Nobody knows who was being funny.' }, widowm: { k: 'armor', b: 'storm', n: 'The Long Widow', m: 'orchard', tr: ['dull', 'brace', 'stubborn'], d: 'It was a sail, then a curtain, then a shroud. Now it is a coat again.' },
  buttons: { k: 'charm', b: 'button', n: 'Five Brass Buttons', m: 'slip', tr: ['thrifty', 'stubborn', 'heavy'], d: 'Off five different tunics. All the same size. All from the same size of man.' }, tags: { k: 'charm', b: 'tag', n: 'The Missing Round', m: 'lamp', tr: ['warm', 'lucky', 'angry'], d: 'Five lamplighters who did not finish their street.' }, strips: { k: 'charm', b: 'strip', n: 'The Paper, Complete', m: 'orchard', tr: ['lucky', 'patient', 'grim'], d: 'Five pages of the Basin Courier. Somebody in it looks a lot like you.' },
};
// Lost things. Five to a set; the whole set is worth more than the five.
export const SETS = {
  buttons: { n: 'Shields\' buttons', one: 'A Shield\'s button', L: ['Brass, chewed', 'Brass, polished every day', 'Brass, with a dent from a pipe', 'Brass, sewn on by somebody who could not sew', 'Brass, with a name inside'] },
  tags: { n: 'Lamplighters\' tags', one: 'A lamplighter\'s tag', L: ['Round 4, Ansel', 'Round 9, Brea', 'Round 11, nobody has the pen', 'Round 16, Little Ansel', 'Round 20. The paint is still soft'] },
  strips: { n: 'Pages of the Courier', one: 'A page of the Courier', L: ['WATER TO COST MORE, WATER SAYS', 'MASKED MAN HELPS; COUNCIL DENIES', 'IMPOUND FULL. IMPOUND TO EXPAND', 'VERDICT EXPECTED MONDAY, ARREST TUESDAY', 'WHO WAS HE? READERS WRITE'] },
};
export const DYES = { ox: { n: 'Oxblood', c: null }, coal: { n: 'Coal', c: '#2b2a2e' }, river: { n: 'River green', c: '#2a5a55' }, tar: { n: 'Tarpaulin', c: '#8a6a2c' }, slate: { n: 'Slate blue', c: '#33496b' }, bone: { n: 'Bone', c: '#b8a684' } };
export const freshBag = () => ({ bag: [], eq: {}, parts: 0, looks: [], look: null, dyes: ['ox'], dye: 'ox', things: {}, got: {}, uid: 1, dry: 0 });
const pct = (t, f) => { const T = TRAITS[t], s = 1 + (f.lv || 0) * .25; return T.add ? (T.flat ? T.v : T.v * s) : T.v * s; };
export const traitText = (t, f) => { const T = TRAITS[t], v = pct(t, f); return T.d(T.add ? Math.round(v) : Math.round(Math.abs(v) * 100)); };
export const base = f => GEAR[f.k][f.b], title = f => f.s ? STORIED[f.s].n : `${f.m ? MAKERS[f.m].n + ' ' : ''}${f.m ? base(f).n.replace(/^The /, '').toLowerCase().replace(/^lamplighter's /, '') : base(f).n}`, blurb = f => f.s ? STORIED[f.s].d : f.m ? MAKERS[f.m].of + '.' : base(f).d;
// One number for comparing two things at a glance. Bought things count for a little; nothing counts for nothing.
export const grade = (S, k, f) => f ? 12 + f.q * 9 + (f.lv || 0) * 4 : GEAR[k][S.gear[k]]?.c ? 8 : 0;
export const worn = (S, k) => { const u = S.loot?.eq[k]; return u ? S.loot.bag.find(f => f.u === u) || null : null; };
export const total = S => SLOTS.reduce((a, k) => a + grade(S, k, worn(S, k)), 0);
export const sets = S => { const n = {}; for (const k of SLOTS) { const f = worn(S, k); if (f?.m) n[f.m] = (n[f.m] || 0) + 1; } return n; };
// Everything the finds add, on top of the plain item each one is made from.
export function bonus(S, o) {
  for (const k of ['heat', 'rally', 'luck', 'coin', 'gcd']) o[k] ??= 1; for (const k of ADDS) o[k] ??= 0; const put = (k, v) => { if (ADDS.has(k)) o[k] += v; else o[k] = (o[k] ?? 1) * v; };
  for (const k of SLOTS) { const f = worn(S, k); if (!f) continue; const u = f.q * .03 + (f.lv || 0) * .03; if (k === 'weapon') put('dmg', 1 + u); else if (k === 'armor') put('def', 1 - u); for (const t of f.tr) { const T = TRAITS[t], v = pct(t, f); put(T.k, T.add ? v : 1 + v); } }
  const n = sets(S); for (const m in n) { const M = MAKERS[m]; if (n[m] >= 2) for (const k in M.two[1]) put(k, M.two[1][k]); if (n[m] >= 3) for (const k in M.three[1]) put(k, M.three[1][k]); } return o;
}
const SLOTW = ['weapon', 'weapon', 'armor', 'armor', 'gadget', 'charm', 'charm'], MAX = 30;
export function make(S, o = {}) {
  const L = S.loot, u = L.uid++; if (o.s) { const T = STORIED[o.s]; return { u, k: T.k, b: T.b, q: 3, m: T.m, tr: [...T.tr], lv: 0, s: o.s }; }
  const q = clamp(o.q ?? (Math.random() < .5 ? 0 : Math.random() < .72 ? 1 : 2), 0, 2), k = o.k || pick(SLOTW), b = o.b || pick(Object.keys(GEAR[k]).filter(i => GEAR[k][i].c)), T = Object.keys(TRAITS).filter(t => TRAITS[t].on.includes(k)).sort(() => Math.random() - .5); return { u, k, b, q, m: q || Math.random() < .4 ? o.m || pick(Object.keys(MAKERS)) : null, tr: T.slice(0, q), lv: 0 };
}
// Three things to choose between, never two alike, and one of them always better than what he has on.
export function three(S, q = 1, first) { const K = ['weapon', 'armor', 'gadget', 'charm'].sort(() => Math.random() - .5), want = Object.entries(sets(S)).sort((a, b) => b[1] - a[1])[0]?.[0]; return [0, 1, 2].map(i => i === 0 && first && !S.loot.got[first] ? make(S, { s: first }) : make(S, { k: K[i], q: Math.min(2, q + (i === 0 ? 1 : 0)), m: i === 1 ? want : undefined })); }
export function keep(S, f) { const L = S.loot; L.bag.push(f); if (f.s) L.got[f.s] = 1; if (f.k === 'armor') look(S, f.b); let lost = null; if (L.bag.length > MAX) { const r = L.bag.filter(x => x !== f && !x.keep && x.q < 3 && !Object.values(L.eq).includes(x.u)).sort((a, b) => a.q - b.q || a.lv - b.lv)[0]; if (r) lost = [r, strip(S, r)]; } return lost; }
export const look = (S, b) => { if (!S.loot.looks.includes(b)) S.loot.looks.push(b); };
export const scrapOf = f => [1, 3, 6, 12][f.q] + (f.lv || 0) * 2;
export function strip(S, f) { const L = S.loot; if (Object.values(L.eq).includes(f.u)) return 0; const i = L.bag.indexOf(f); if (i < 0) return 0; L.bag.splice(i, 1); const n = scrapOf(f); L.parts += n; return n; }
export const mendCost = f => (f.lv || 0) >= 3 ? null : 4 + (f.lv || 0) * 4 + f.q * 3;
export function mend(S, f) { const c = mendCost(f); if (c === null || S.loot.parts < c) return false; S.loot.parts -= c; f.lv = (f.lv || 0) + 1; return true; }
export function don(S, f) { S.gear[f.k] = f.b; S.loot.eq[f.k] = f.u; f.nw = 0; }
export const doff = (S, k) => { S.loot.eq[k] = null; };
// ---- in the world ----
const MESH = { weapon: 'gReel', armor: 'gPouch', gadget: 'gKit', charm: 'gCharm' };
export const finds = {
  get bagOn() { return this.player?.id === 'nobody' && (this.mode === 'patrol' || this.mode === 'raid') && !this.replay; },
  // Something falls where he fell. It jumps, settles, and waits to be walked over.
  spill(p, o) { const a = Math.random() * 6.28, r = .6 + Math.random() * .7, q = [p[0] + Math.sin(a) * r, p[1], p[2] + Math.cos(a) * r], ok = !this.nav || this.nav.ok(q[0], q[2]), e = ok ? q : [...p]; e[1] = (this.phys.ground(e[0], p[1] + .3, e[2], .6, 2) ?? p[1]) + .16; const F = { p0: [p[0], p[1] + .9, p[2]], p1: e, t: 0, ...o }; if (o.f || o.thing) F.d = this.prop(o.f ? MESH[o.f.k] : 'gCharm', F.p0, 0, { s: 2.1 }); (this.floor ||= []).push(F); return F; },
  // Who was carrying what. A run of nothing makes the next one likelier, so luck never goes on for long.
  dropFrom(a) {
    if (!this.bagOn || a.looted) return; a.looted = true; const S = this.save, g = this.gs || {}, luck = g.luck || 1, big = a.id === 'brute'; if (g.mend && a.byPlayer) this.player.hp = Math.min(this.player.maxhp, this.player.hp + g.mend); if (STORIED[a.storied] && !S.loot.got[a.storied]) { this.spill(a.pos, { f: make(S, { s: a.storied }) }); this.spill(a.pos, { marks: 15 }); return; } if (a.storied) { this.spill(a.pos, { f: make(S, { q: 2 }) }); this.spill(a.pos, { marks: 15 }); return; }
    if (Math.random() < .5) this.spill(a.pos, { marks: 1 + Math.random() * 3 * (big ? 3 : 1) | 0 || 1 }); if (Math.random() < (big ? .8 : .3) * luck) this.spill(a.pos, { parts: big ? 3 : 1 }); const L = S.loot; L.dry++; if (Math.random() < (big ? .85 : a.id === 'gunner' ? .2 : .1 + L.dry * .025) * luck) { L.dry = 0; this.spill(a.pos, { f: make(S, { q: big ? 1 + (Math.random() < .4) : undefined, m: a.maker }) }); }
  },
  tickFloor(dt) {
    const L = this.floor; if (!L?.length) return; const P = this.player; for (const F of [...L]) {
      F.t += dt; const u = Math.min(1, F.t / .55), y = Math.sin(u * Math.PI) * 1.1; F.pos = F.pull ? F.pos : [lerp(F.p0[0], F.p1[0], u), lerp(F.p0[1], F.p1[1], u) + y * (1 - u * .4), lerp(F.p0[2], F.p1[2], u)]; if (u >= 1 && !F.down) { F.down = 1; this.audio?.click?.(F.pos); }
      const q = F.f ? F.f.q : 0, c = F.f ? TIER[q].g : F.thing ? [.5, 1.9, 1.8] : F.marks ? [2.1, 1.6, .6] : [1.2, 1.2, 1.25], d = P ? flat(P.pos, F.pos) : 99; if (F.d) this.moveProp(F.d, [F.pos[0], F.pos[1] + .12 + Math.sin(this.time * 2.2 + F.p1[0]) * .05, F.pos[2]], quat.axis([0, 1, 0], this.time * 1.3), 2.1);
      if (d < 45) { const g = this.fx.out, a = .5 + .2 * Math.sin(this.time * 4 + F.p1[2]); if (F.d) { const H = 1.1 + q * .55; for (let i = 0; i < 7; i++) g.push({ d: [F.pos[0], F.p1[1] + .1 + H * i / 7, F.pos[2], .05 + q * .012, ...c, (1 - i / 7) * a * .55, 0, 0, 0, 0] }); g.push({ d: [F.pos[0], F.p1[1] - .08, F.pos[2], .42, ...c, .55, 0, 0, 0, 3] }); for (let i = 0; i <= q && F.f; i++) { const x = (i - q / 2) * .17, cy = Math.cos(this.camYaw), sy = Math.sin(this.camYaw); g.push({ d: [F.pos[0] - cy * x, F.p1[1] + H + .25, F.pos[2] + sy * x, .055, ...c.map(v => v * 1.6), .95, 0, 0, 0, 0] }); } } else for (let i = 0; i < 2; i++) g.push({ d: [F.pos[0] + i * .07, F.pos[1] + .03 + i * .05, F.pos[2], .04, ...c.map(v => v * 1.5), .9, 0, 0, 0, 0] }); }
      if (F.down && P?.alive && P.id === 'nobody' && d < (F.f || F.thing ? 1.25 : 3.2)) F.pull = 1; if (F.pull) { const v = sub(add(P.pos, [0, .9, 0]), F.pos), l = Math.hypot(...v); F.pos = l < .35 ? null : add(F.pos, mul(norm(v), Math.min(l, 11 * dt))); if (!F.pos) this.pocket(F); } else if (F.t > 150 && d > 40 && !F.stay) this.unspill(F);
    }
  },
  unspill(F) { const i = this.floor.indexOf(F); if (i >= 0) this.floor.splice(i, 1); if (F.d) this.drop(F.d); },
  pocket(F) {
    const S = this.save, P = this.player; this.unspill(F); if (F.marks) { const n = Math.max(1, Math.round(F.marks * (this.gs?.coin || 1))); S.marks += n; this.audio?.coin(); this.ui.pop?.('marks', n); } else if (F.parts) { S.loot.parts += F.parts; this.audio?.click(P.pos); this.ui.pop?.('parts', F.parts); this.tip('parts', 'Parts. Spend them at the bench to make something he owns better.'); } else if (F.thing) { this.lost(F.thing[0], F.thing[1]); F.on?.(); } else if (F.f) this.take(F.f);
  },
  take(f) { const S = this.save, old = worn(S, f.k), up = grade(S, f.k, f) - grade(S, f.k, old); f.nw = 1; const out = keep(S, f); this.stats.finds = (this.stats.finds || 0) + 1; this.audio?.coin(); if (f.q >= 2) this.audio?.bell?.(null, .5); this.fx.ring(add(this.player.pos, [0, .1, 0]), .7, TIER[f.q].g, .6); this.ui.find?.(f, up); if (out) this.ui.toast(`His pockets are full. He takes an old one apart for ${out[1]} parts.`, 4); this.tip('finds', /pad|touch/.test(this.input.device) ? 'His pockets are in the pause menu: wear it, or take it apart for parts.' : '‹bag› opens his pockets: wear it, or take it apart for parts.'); },
  lost(k, i) { const S = this.save, T = S.loot.things[k] ||= []; if (!T.includes(i)) T.push(i); this.audio?.paper?.(); const N = SETS[k]; this.ui.toast(`${N.one}. "${N.L[i]}". ${T.length} of ${N.L.length}.`, 5); if (T.length === N.L.length && !S.loot.got[k]) { const f = make(S, { s: k }); this.later(1.2, () => { this.ui.toast(`All of the ${N.n.toLowerCase()}. He strings them together.`, 5); this.take(f); }); } },
  // Nobody has to crawl about in the gutter at the end of a night: whatever was left lying goes in his pockets.
  sweep() { for (const F of [...this.floor || []]) { this.unspill(F); if (F.f) { F.f.nw = 1; keep(this.save, F.f); } else if (F.marks) this.save.marks += F.marks; else if (F.parts) this.save.loot.parts += F.parts; } },
  dye(id) { const S = this.save; if (!S.loot.dyes.includes(id)) { S.loot.dyes.push(id); this.ui.toast(`A coat dye: ${DYES[id].n.toLowerCase()}. The bench will put it on for nothing.`, 5); } },
};

