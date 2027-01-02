// What Saint Nobody wears and carries on Alter Earth. Equipment, not powers: made, bought, dented and mended by people there.
import { add, sub, mul, norm, quat, mat4, mad, clamp, hex } from '../math.js';
import { props } from './props.js';
import { bonus, freshBag, DYES, look } from './loot.js';
const flat = (a, b) => Math.hypot(a[0] - b[0], a[2] - b[2]);
import { styled } from './styles.js';
export const GEAR = {
  weapon: {
    hands: { n: 'Wrapped hands', d: 'The full set of strings. Can pick up what other people drop.', c: 0, s: {} },
    knuckles: { n: 'Rivet knuckles', d: 'The same strings, with more behind them.', c: 40, s: { dmg: 1.2 }, look: [['gKnuck', 'handL', [.05, -.085, .012]], ['gKnuck', 'handR', [-.05, -.085, .012]]] },
    baton: { n: "Lamplighter's baton", d: 'Quick and light. It wins time more than it wins fights.', c: 55, s: { dmg: .44, rate: 1.32, arm: 'baton' }, back: 'baton' },
    rivet: { n: 'Rivet gun', d: 'Fourteen rivets a night. They nail coats to walls and guns out of hands. Loud, and the Shields come faster.', c: 75, s: { dmg: .9, arm: 'gun' }, back: 'gun' },
    hammer: { n: 'Bell hammer', d: 'Slow. Breaks guards and footing like nothing else.', c: 90, s: { dmg: .74, rate: .82, pz: 1.8, arm: 'hammer' }, back: 'hammer' },
  },
  armor: {
    coat: { n: 'The oxblood coat', d: 'Warm. Known on every street, for good and bad.', c: 0, s: {} },
    rig: { n: 'Line-crew rig', d: 'Faster on his feet and quicker to find his Nerve. Protects nothing.', c: 50, s: { run: 1.1, dodge: 1.12, nerve: 1.35, def: 1.08 }, look: [['gHarness', 'chest', [0, 0, 0]], ['gPouch', 'root', [.235, -.02, .05]], ['gPouch', 'root', [-.235, -.02, .05]]] },
    deck: { n: 'Deck-plate vest', d: 'Takes a third off most blows. He dodges like a wardrobe.', c: 80, s: { def: .66, dodge: .86, run: .95 }, look: [['gPlateF', 'chest', [0, .0, .0]], ['gPaul', 'clavL', [.0, 0, 0]], ['gPaulR', 'clavR', [.0, 0, 0]]] },
    storm: { n: 'Storm mantle', d: 'Shields lose him faster. A held guard costs half as much.', c: 65, s: { chip: .5, fade: 2.6, def: .92 }, look: [['gMantle', 'chest', [0, 0, 0]]] },
  },
  gadget: {
    none: { n: 'Nothing', d: 'Empty hook on the belt.', c: 0, s: {} },
    bell: { n: 'Hand bell', d: 'Everyone within six metres loses their footing.', c: 45, n0: 2, s: {}, look: [['gBell', 'root', [-.2, -.03, .15]]] },
    line: { n: 'Hook line', d: 'Pulls one of them to you, and whatever they were holding out of their hands.', c: 45, n0: 3, s: {}, look: [['gReel', 'root', [-.255, -.02, -.03]]] },
    flare: { n: 'Lamp flare', d: 'Blinds a room. The Shields lose sight of you.', c: 40, n0: 2, s: {}, look: [['gFlare', 'root', [-.2, -.03, .15]]] },
    kit: { n: 'Field dressing', d: 'Patches him up in the middle of it.', c: 35, n0: 2, s: {}, look: [['gKit', 'root', [-.13, -.02, .2]]] },
  },
  // Small things. People press them on him, or he finds them and cannot put them down.
  charm: {
    bare: { n: 'Nothing', d: 'No string round his neck.', c: 0, s: {} },
    tag: { n: "Lamplighter's tag", d: 'A little more Nerve. Somebody\'s round, somebody\'s number.', c: 30, s: { nerve: 1.1 }, look: [['gCharm', 'root', [.16, -.03, .17]]] },
    button: { n: 'Brass button', d: 'Blows cost a little less. Off a tunic that did its job.', c: 30, s: { def: .96 }, look: [['gCharm', 'root', [.16, -.03, .17]]] },
    strip: { n: 'Folded page', d: 'A little more turns up. He cannot say why he kept it.', c: 30, s: { luck: 1.12 }, look: [['gCharm', 'root', [.16, -.03, .17]]] },
    stone: { n: 'River stone', d: 'Wins back more of a hurt. It is always warm.', c: 30, s: { rally: 1.15 }, look: [['gCharm', 'root', [.16, -.03, .17]]] },
  },
};
export const SLOTS = ['weapon', 'armor', 'gadget', 'charm'], LABEL = { weapon: 'Weapon', armor: 'Armor', gadget: 'Gadget', charm: 'Small thing' };
export const freshGear = () => ({ weapon: 'hands', armor: 'coat', gadget: 'none', charm: 'bare', own: ['hands', 'coat', 'none', 'bare'] });
export { freshBag };
export const item = (S, k) => GEAR[k][S.gear?.[k]] || Object.values(GEAR[k])[0];
export function stats(S) { const o = { dmg: 1, rate: 1, pz: 1, def: 1, run: 1, dodge: 1, nerve: 1, chip: 1, fade: 1, arm: null }; for (const k of SLOTS) { const s = item(S, k).s; for (const q in s) o[q] = q === 'arm' ? s[q] : (o[q] ?? 1) * s[q]; } return styled(S, S.loot ? bonus(S, o) : o); }
// Marks buy it; a corrupt city charges more.
export const price = (S, it) => Math.round(it.c * (1 + clamp((S.rot || 0) / 100, 0, 1) * .5) / 5) * 5;
export function buy(S, k, id) { const it = GEAR[k][id], c = price(S, it); if (S.gear.own.includes(id) || S.marks < c) return false; S.marks -= c; S.gear.own.push(id); S.gear[k] = id; if (S.loot) { S.loot.eq[k] = null; if (k === 'armor') look(S, id); } return true; }
// Put it on him: numbers for the fight rules and things you can see.
export function wear(G, P) {
  if (!P || P.id !== 'nobody') return; const S = G.save; G.eqRiv = 14; G.gs = stats(S); strip(G, P); if (P.prop?.eq) P.unhold(); P.run = 6.1 * G.gs.run; P.att = []; const put = (n, b, o, q) => { const d = { mesh: props()[n], m: mat4.id(), pm: mat4.id(), rad: 3 }; G.dynamics.push(d); P.att.push({ d, b, o, q }); };
  const L = S.loot; for (const k of SLOTS) { const it = k === 'armor' && L?.look ? GEAR.armor[L.look] : item(S, k); for (const [n, b, o] of it.look || []) put(n, b, o); } const dy = DYES[L?.dye]?.c; P.r3.dye = dy ? hex(dy) : null; const bk = item(S, 'weapon').back; if (bk) { put(bk, 'chest', [.17, -.3, -.2], quat.mul(quat.axis([0, 0, 1], .5), quat.axis([1, 0, 0], -Math.PI / 2))); P.att.at(-1).back = true; } G.charge = (item(S, 'gadget').n0 || 0) && item(S, 'gadget').n0 + Math.round(G.gs.uses || 0); P.anim?.(.001); for (const a of P.att) a.d.pm.set(a.d.m);
}
// Something a man is known by, hung on him the same way.
export function pin(G, P, L) { P.att ||= []; for (const [n, b, o, q] of L.flatMap(([k, id]) => GEAR[k][id].look || [])) { const d = { mesh: props()[n], m: mat4.id(), pm: mat4.id(), rad: 3 }; G.dynamics.push(d); P.att.push({ d, b, o, q }); } }
export function strip(G, P) { for (const a of P?.att || []) { const i = G.dynamics.indexOf(a.d); if (i >= 0) G.dynamics.splice(i, 1); } if (P) P.att = null; }
export function follow(P) { for (const a of P.att) { a.d.pm.set(a.d.m); const q = P.rig.rot(a.b); mat4.trs(add(P.rig.at(a.b), quat.rot(q, a.o)), a.q ? quat.mul(q, a.q) : q, 1, a.d.m); a.d.hidden = !P.vis || (a.back && !!P.prop); } }
// The equipped weapon comes to hand when a fight starts and goes back when it is over.
export function ready(G, P) { const arm = G.gs?.arm; if (!arm) return; const gun = arm === 'gun'; if (gun && !(G.eqRiv > 0)) return; if ((P.combat || (gun && G.input.is('aim'))) && !P.prop && P.state === 'free' && !G.clinch) { P.hold(arm); P.prop.eq = true; if (gun) G.riv = G.eqRiv; P.dur = 1e9; G.audio?.click(P.pos); } }
export function gadget(G, P) {
  const id = G.save.gear?.gadget; if (!id || id === 'none') { G.tip('nogad', 'Nothing on the belt. The bench sells gadgets.'); return; } if (G.gadCd > 0 || P.state === 'down' || P.state === 'ko' || G.clinch) return; if (!(G.charge > 0)) { G.tip('empty', 'Spent. It is refilled at the bench, or the next time you wake here.'); return; }
  const near = r => G.actors.filter(a => a.team === 'foe' && a.fighting && flat(a.pos, P.pos) < r), off = a => { G.tokens.delete(a); if (a.state !== 'down' && a.state !== 'held') a.open(a.armor ? 1.1 : 1.9); }; let used = true;
  if (id === 'bell') { const L = near(6); L.forEach(off); G.audio?.bell(P.pos, 1); for (const r of [1.2, 3, 5]) G.fx.ring(add(P.pos, [0, .3, 0]), r, [2.4, 2, 1.1], .5); G.shake(.4); G.slow(.4, .25); }
  else if (id === 'line') { const T = P.near?.pos && !P.near.beast && flat(P.near.pos, P.pos) < 11 ? P.near : near(11).sort((a, b) => flat(a.pos, P.pos) - flat(b.pos, P.pos))[0]; if (!T || !T.fighting) used = false; else { const d = norm(sub(P.pos, T.pos)), h = P.at('handL'); G.fx.line(h, T.at('chest'), [2.4, 2, 1.4], .014, 1); if (T.prop && T.prop.n !== 'shield' && !T.armor) { const n = T.prop.n; T.unhold(); G.dropArm?.(T.pos, n); } off(T); T.kv = mul(d, T.armor ? 5 : 3 + flat(T.pos, P.pos) * 4.6); G.audio?.whoosh(P.pos, 1.8); G.audio?.clang(T.pos, .5); } }
  else if (id === 'flare') { near(8).forEach(off); G.fx.burst(P.at('chest'), 2.6, [6, 5, 3.4]); G.lightsX.push({ pos: add(P.pos, [0, 2, 0]), col: [60, 48, 30], r: 16, shadow: false }); const l = G.lightsX.at(-1); G.later(.35, () => { const i = G.lightsX.indexOf(l); if (i >= 0) G.lightsX.splice(i, 1); }); G.notice = Math.max(0, G.notice - 1.5); G.seen = 0; G.audio?.shot(P.pos); }
  else if (id === 'kit') { if (P.hp > P.maxhp - 5) used = false; else { P.hp = Math.min(P.maxhp, P.hp + 42); P.rally = 0; G.audio?.paper(); G.fx.ring(P.at('chest'), .5, [.7, 2, 1.7], .5); } }
  if (used) { G.charge--; G.gadCd = 1.2 * (G.gs?.gcd || 1); G.stats.gadgets = (G.stats.gadgets || 0) + 1; }
}
void mad;
