// How he fights, what they have learned about it, who remembers losing to him, and what it does to his hands.
import { clamp, add, sub, mul, norm, mat4, quat } from '../math.js';
import { MOVES } from './moves.js';
import { props } from './props.js';
import { year, years, words } from '../story/clock.js';
import { nameFor, meet } from '../story/folk.js';
const flat = (a, b) => Math.hypot(a[0] - b[0], a[2] - b[2]), pick = a => a[Math.random() * a.length | 0];
// Three ways of doing it. Each one gets better by being used, and only by being used.
Object.assign(MOVES, {
  rHook: { clip: 'hook', t: [.2, .32], dmg: 15, range: 2.2, reach: 1.05, hit: 'hitL', push: 7, pz: 1.5, aoe: 1.7, L: 'rBack', H: 'rToll', w: 2, at: 'head', big: 1, rate: .9 },
  rBack: { clip: 'back', t: [.24, .38], dmg: 17, range: 2.35, reach: 1.15, hit: 'hitR', push: 8, pz: 1.6, aoe: 1.9, L: 'rHook', H: 'rToll', w: 2, at: 'head', big: 1, rate: .95 },
  rToll: { clip: 'slam', t: [.42, .56], dmg: 31, range: 2.7, reach: 1.1, hit: 'fall', push: 10, pz: 2, brk: 1, aoe: 6.3, L: 'rHook', H: 'rToll', w: 3, at: 'head', big: 1, rate: .95 },
  gJab: { clip: 'jab', t: [.13, .2], dmg: 5, range: 1.8, reach: 1.02, hit: 'hitF', L: 'gCross', H: 'gSweep', w: 0, at: 'head', rate: 1.3 },
  gCross: { clip: 'cross', t: [.15, .24], dmg: 6, range: 1.85, reach: 1.05, hit: 'hitR', pz: 1.15, L: 'gBody', H: 'gSweep', w: 0, at: 'head', rate: 1.35 },
  gBody: { clip: 'hook', t: [.2, .3], dmg: 8, range: 1.8, reach: .95, hit: 'hitL', pz: 1.4, L: 'gJab', H: 'gSweep', w: 1, at: 'gut', rate: 1.4 },
  gSweep: { clip: 'kick', t: [.22, .33], dmg: 12, range: 2, reach: 1.1, hit: 'fall', push: 2, pz: 1.2, brk: .5, L: 'stomp', H: 'gSweep', w: 1, at: 'gut', rate: 1.25 },
});
for (const k of ['rHook', 'rBack', 'rToll', 'gJab', 'gCross', 'gBody', 'gSweep']) MOVES[k].id = k;
export const STYLES = {
  brawl: { n: 'Brawler', d: 'Close, untidy and stubborn. It wins back what it loses.', s: {}, p: ['Hitting back quickly returns a quarter more', 'Keeps hold of a man for longer', 'Hits a tenth harder', 'Finishing somebody gives him Nerve'] },
  bell: { n: 'Bell Ringer', d: 'Slow and wide. Every swing is for everybody who is standing there.', s: { dodge: .92 }, m: { jab: 'rHook', body: 'rToll' }, p: ['Breaks footing a fifth faster', 'A heavy blow cannot be knocked out of his hands', 'Reaches further', 'The last blow of a string rings the whole street'] },
  ghost: { n: 'Ghost', d: 'Quick, light and quiet. It is better when they do not know that he is there.', s: { dodge: 1.1, run: 1.04 }, m: { jab: 'gJab', body: 'gSweep', kick: 'gSweep' }, p: ['A dodge protects him for longer', 'Takes men quietly from further off, and big ones from the front', 'A tenth quicker', 'After a well-timed dodge, nothing he throws can be guarded'] },
};
const AT = [0, 90, 260, 560, 1000];
export const freshSty = () => ({ on: 'brawl', xp: { brawl: 0, bell: 0, ghost: 0 } });
export const rank = (S, k) => { const x = S.sty?.xp[k] || 0; let r = 1; for (let i = 1; i < AT.length; i++) if (x >= AT[i]) r = i + 1; return r; };
export const toNext = (S, k) => { const r = rank(S, k), x = S.sty?.xp[k] || 0; return r > 4 ? 1 : (x - AT[r - 1]) / (AT[r] - AT[r - 1]); };
export const HURT = { hand: ['his hand', 'a bad hand', 'Lifting at home will be harder.'], rib: ['his ribs', 'bad ribs', 'Pulling and breathing at home will be harder.'], leg: ['his leg', 'a bad leg', 'He will be slow on it at home.'] };
export const freshHurt = () => ({ hand: 0, rib: 0, leg: 0, t: 0 });
export const hurts = S => Object.keys(HURT).filter(k => S.hurt?.[k] > 0);
// Hours mend it, one step at a time, whichever world he spends them in.
export function mendHours(S, n) { const H = S.hurt; if (!H) return; H.t += n; while (H.t >= 2.5) { H.t -= 2.5; const k = Object.keys(HURT).sort((a, b) => H[b] - H[a])[0]; if (H[k] > 0) H[k]--; } }
export function styled(S, o) { const k = S.sty?.on || 'brawl', r = rank(S, k), s = STYLES[k].s; for (const q in s) o[q] = (o[q] ?? 1) * s[q]; if (k === 'brawl') { if (r > 1) o.rally = (o.rally || 1) * 1.25; if (r > 3) o.dmg *= 1.1; } if (k === 'bell' && r > 1) o.pz = (o.pz || 1) * 1.2; if (k === 'ghost' && r > 3) o.rate *= 1.1; const h = S.hurt; if (h) { o.dmg *= 1 - .04 * h.hand; o.run *= 1 - .04 * h.leg; o.dodge *= 1 - .03 * h.leg; } return o; }
// What kind of thing a blow was, as the men on the other end of it would put it.
const CAT = { kick: 'kick', tackle: 'charge', gSweep: 'kick', body: 'heavy', upper: 'heavy', slam: 'heavy', hay: 'heavy', rToll: 'heavy', clear: 'heavy', jab: 'light', cross: 'light', hook: 'light', butt: 'light', rHook: 'light', rBack: 'light', gJab: 'light', gCross: 'light', gBody: 'light', wSwing: 'arm', wBack: 'arm', wOver: 'arm' };
export const KNOWN = { kick: 'the kick', charge: 'the running start', heavy: 'the big swing', light: 'the quick hands', arm: 'the pipe', throw: 'being taken hold of', catch: 'having their blows caught', dodge: 'the sidestep', drop: 'the roofs', dark: 'the lamps going out', gun: 'the rivets', hush: 'somebody behind them' };
const WEIGHT = { light: .42, heavy: .9, gun: .5 };
// Men who remember him. Scars are told apart by shape.
const SCAR = { eye: { n: 'the eye', a: [['rPatch', 'head', [-.006, .052, .002]]] }, jaw: { n: 'the jaw', a: [['rJaw', 'head', [0, .05, .004]]] }, brow: { n: 'the head', a: [['rBand', 'head', [0, .052, .002]]] }, arm: { n: 'the arm', a: [['rBrace', 'foreR', [0, 0, 0]], ['rBrace', 'foreL', [0, 0, 0]]] } };
export const RANK = ['a hand', 'a corner man', 'a captain', 'a boss', 'the one they all answer to'];
const BACK = {
  won: [r => `You fell down. I was THERE. I have dined on it for ${years(r.gap)}.`, r => `It is you. It is really you. I told my wife that I put you on the ground, and she said, "Of course you did, dear."`, r => `${r.Gap} years. I kept the coat I was wearing. There is a bit of you on it.`],
  lost: [r => `You did this to ${r.scar}. I have had ${years(r.gap)} to think about what I would say, and now I cannot remember any of it.`, r => `I was nobody, when you did that. Now I have eleven men and a desk. I should thank you. I am not going to.`, r => `You have not changed. That is the worst of it. LOOK at me. Look what it did to me, and you have not even changed your coat.`],
  ran: [r => `I ran. Everybody knows that I ran. ${r.Gap} years of people being nice about it.`, r => `Last time I had somewhere to be. I have cleared the whole evening.`],
  kin: [r => `You will not know me. You knew my father. He used to do an impression of you at dinner.`, r => `He said that you would be old by now. He said that it would be easy. He was wrong about most things.`] };
export const styles = {
  sk(k, r) { const S = this.save; return !!S.sty && S.sty.on === k && rank(S, k) >= r; },
  styleMove(n, armed) { if (armed || this.save.sty?.on === 'brawl') return n; return STYLES[this.save.sty?.on]?.m?.[n] || n; },
  setStyle(k) { const S = this.save, P = this.player; if (!STYLES[k] || S.sty.on === k) return; S.sty.on = k; this.regs?.(); this.ui.toast(`<b>${STYLES[k].n}.</b> ${STYLES[k].d}`.replace(/<\/?b>/g, ''), 3); this.audio?.click(P?.pos); this.audio?.whoosh(P?.pos, k === 'bell' ? .5 : k === 'ghost' ? 1.9 : 1); if (P) this.fx.ring(add(P.pos, [0, .08, 0]), 1.1, k === 'bell' ? [2.2, 1.7, .8] : k === 'ghost' ? [.8, 1.2, 1.8] : [2, .8, .6], .4); },
  nextStyle() { const K = Object.keys(STYLES), S = this.save; this.setStyle(K[(K.indexOf(S.sty.on) + 1) % K.length]); },
  earn(n) { const S = this.save, k = S.sty?.on; if (!k || this.mode === 'practice' || this.trial) return; const r = rank(S, k); S.sty.xp[k] += n; const q = rank(S, k); if (q > r) { this.regs?.(); this.audio?.sting?.('win', .6); this.ui.mission(STYLES[k].n, `${['', '', 'Second', 'Third', 'Fourth', 'Fifth'][q]} nature`, STYLES[k].p[q - 2]); } },
  // ---- what they know ----
  using(k, w) { const H = this.save.habit ||= { n: {}, told: {} }; if (!k || this.trial || this.mode === 'practice') return; for (const q in H.n) H.n[q] *= .985; H.n[k] = (H.n[k] || 0) + (w ?? WEIGHT[k] ?? 1); const v = this.know(k); if (v > .38 && !H.told[k]) { H.told[k] = 1; this.later(1.2, () => this.sextonSays?.(`They have started to expect ${KNOWN[k]}. People talk. I would do something else for a while.`, 6)); } for (const q in H.told) if (H.told[q] && q !== k && this.know(q) < .12) { H.told[q] = 0; if (!this.director?.bot) this.ui.toast(`They have stopped expecting ${KNOWN[q]}.`, 3.5); } },
  usedMove(m) { this.using(CAT[m.id]); },
  // 0 to 1: how ready the next man is for this particular thing.
  know(k) { const H = this.save.habit?.n; if (!H || !k) return 0; let T = 0; for (const q in H) T += H[q]; const s = (H[k] || 0) / Math.max(1, T); return clamp((s - .3) / .36) * clamp((T - 9) / 16) * Math.min(1, .45 + this.skill); },
  catOf: m => CAT[m?.id],
  // ---- what it does to him ----
  hurtOf(k) { return this.save.hurt?.[k] || 0; },
  injure(k, n = 1) { const S = this.save, H = S.hurt; if (!H || this.trial || this.mode === 'practice' || S.issue < 2 || this.time - (this.injT ?? -99) < 45 || H[k] >= 3) return; this.injT = this.time; H[k] = Math.min(3, H[k] + n); this.regs?.(); this.ui.toast(`He has hurt ${HURT[k][0]}. ${HURT[k][2]}`, 5.5); this.audio?.crack?.(this.player?.pos); },
  // ---- men who remember ----
  rivalOf(a) { return a?.rival && this.save.rivals?.find(r => r.id === a.rival); },
  rivalWon(a) { // a man has just put him on the ground
    const S = this.save; if (!a || a.isPlayer || a.team !== 'foe' || a.beast || a.chief || a.storied || this.trial || this.mode === 'practice' || S.issue < 2) return null; let r = this.rivalOf(a); if (r) { r.w++; r.rank = Math.min(4, r.rank + 1); r.y = year(S); r.how = 'won'; this.later(3.4, () => this.ui.toast(`${r.n} put him down again. They will make him ${RANK[r.rank]} for it.`, 6)); return r; }
    r = this.newRival(a, 'won'); if (r) this.later(3.4, () => this.ui.toast(`The man who put him down is called ${r.n}. He is going to be telling people about it.`, 6)); return r; },
  rivalRan(a) { const r = this.newRival(a, 'ran'); if (!r) return; a.fled = true; a.set('free'); a.team = 'civ'; a.combat = false; a.brain = null; a.scripted = false; a.keepIdle = false; a.idleP = undefined; const P = this.player, v = norm(sub(a.pos, P.pos)), k = this.nav?.snap(a.pos[0] + v[0] * 22, a.pos[2] + v[2] * 22, 12); if (k >= 0) a.goTo(this.nav.pos(k), 5.8, .6); this.bark(a, pick(['No. No, not tonight. NO.', 'You never saw me!', 'I will REMEMBER this!'])); this.later(7, () => a.gone || a.remove()); this.later(2.5, () => this.ui.toast(`${r.n} got away. He looked back, once.`, 5)); },
  // One in a few of the men who have had enough goes over the nearest wall instead.
  runsOff(b) { const S = this.save; if (b.storied || b.chief || b.rival || b.street || S.issue < 2 || this.trial || this.mode !== 'patrol' || (S.rivals || []).filter(r => r.st === 'out').length >= 3 || Math.random() > .2) return false; this.rivalRan(b); this.onDown?.(b); return true; },
  newRival(a, how) { const S = this.save, L = S.rivals ||= []; if (!['breaker', 'hook', 'brute', 'shield', 'gunner'].includes(a.id) || L.filter(r => r.st === 'out').length >= 5) return null; const sc = Object.keys(SCAR), r = { id: 'r' + (S.rivalN = (S.rivalN || 0) + 1), n: nameFor(S, 'm'), fm: a.id, b: year(S) - 20 - (Math.random() * 12 | 0), rank: how === 'won' ? 1 : 0, sc: sc[(S.rivalN - 1) % 4], w: how === 'won' ? 1 : 0, l: how === 'won' ? 0 : 1, m: 0, y: year(S), how, st: 'out' }; L.push(r); if (L.length > 24) { const i = L.findIndex(q => q.st !== 'out'); if (i >= 0) L.splice(i, 1); } return r; },
  // Whoever is owed a second meeting by now. Old men send their sons.
  rivalDue() { const S = this.save, y = year(S), L = (S.rivals || []).filter(r => r.st === 'out' && y - r.y >= 2 && r.li !== S.issue); for (const r of L) if (y - r.b > 62) { const last = r.n.split(' ').pop(); r.st = 'old'; const k = { ...r, id: 'r' + (S.rivalN = (S.rivalN || 0) + 1), n: nameFor(S, 'm', last), b: y - 24 - (Math.random() * 8 | 0), rank: Math.max(1, r.rank - 1), how: 'kin', w: 0, l: 0, m: 0, y: y - 4, st: 'out', pa: r.n }; S.rivals.push(k); return k; } for (const r of L) if (y - r.y >= 14 && !r.grew) { r.grew = 1; r.rank = Math.min(4, r.rank + 1); } return L.sort((a, b) => b.rank - a.rank || a.y - b.y)[0] || null; },
  // Dress a man as this rival: older, higher up, and marked.
  rivalBe(a, r) { const S = this.save, A = year(S) - r.b, old = clamp((A - 46) / 16); a.rival = r.id; a.title = r.n.toUpperCase(); a.storied = undefined; a.hp = a.maxhp = a.maxhp * (1.25 + r.rank * .38) * (1 - old * .25); a.pm *= 1 + r.rank * .16; a.run *= 1 - old * .18; a.size = 1.03 + r.rank * .025; a.h *= a.size; a.gate = 8; const g = old * .5; a.r3.tint = [1.05 - r.rank * .1 + g * .2, .95 - r.rank * .06 + g * .25, .95 + g * .3, 1]; for (const [n, b, o] of SCAR[r.sc].a) { const d = { mesh: props()[n], m: mat4.id(), pm: mat4.id(), rad: 3 }; this.dynamics.push(d); (a.att ||= []).push({ d, b, o, q: quat.axis([0, 1, 0], 0) }); } return a; },
  rivalLine(r) { const S = this.save, gap = Math.max(1, year(S) - r.y), q = { gap, scar: SCAR[r.sc].n }; q.Gap = words(gap); q.Gap = q.Gap[0].toUpperCase() + q.Gap.slice(1); return pick(BACK[r.how] || BACK.lost)(q); },
  rivalEnd(r, v) { // 0 let go, 1 handed over, 2 slipped off while nobody was looking
    const S = this.save; r.y = year(S); r.li = S.issue; r.l++; r.how = 'lost'; r.grew = 0; const say = t => { this.ui.toast(t, 6); (S.bk.cur && (S.bk.cur.mean ||= []))?.push(t); };
    if (v === 1) { r.y += 5; S.rot = Math.max(0, S.rot - 2); S.shields++; say(`${r.n} went with the Shields. He asked them how long. They told him.`); return 'held'; } if (v === 2) { say(`${r.n} was gone when he looked round.`); return 'ran'; } r.m++; if (r.m >= 2 || r.rank < 2 && !r.w) { r.st = 'done'; meet(S, { n: r.n, g: 'm', age: year(S) - r.b, w: 'freed', how: 'you had me twice and you let me get up', r: `once ${RANK[r.rank]} for the other side` }).tough = 1 + r.rank; say(`${r.n} sat there for a while. Then he asked if anybody needed a hand with anything.`); return 'turned'; } say(`${r.n} went. He did not run. He looked back, twice.`); return 'freed'; },
};
void mul; void flat;
