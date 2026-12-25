// Pure simulation: no DOM, no rendering. Runs in the browser and in node (see tests/).
import { SPECIES, SP, STAGES, TOOLS, ROPE_CAP, FOLDS, PEOPLE, CHRONICLE, TOTAL_YEARS } from './data.js';

const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
export const SAVE_VERSION = 1;

export function mulberry(seed) {
  let a = seed >>> 0;
  const f = () => { a = (a + 0x6D2B79F5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
  f.state = () => a; f.set = v => { a = v >>> 0; };
  return f;
}

export const WORK_RATE = { wood:1.9, pitch:.75, grain:3, cord:.7, build:1.4, tend:1, watch:1 };
// what Noah gathers per second of work before tools (the 3D game pays this out per swing)
export const SECOND_YIELD = { wood:4.2, pitch:2, grain:5, cord:2.1, build:1.9 };
export const TIER_VALUE = [0, 14, 30, 50, 78];

export function freshState(seed = (Math.random() * 1e9) | 0) {
  return {
    v: SAVE_VERSION, seed, rng: seed, year: 0, faith: 20,
    res: { wood: 12, pitch: 0, grain: 40, cord: 20 },
    ark: { stage: 0, work: 0 },
    herds: {}, nextId: 1,
    tools: { axe:0, net:0, sandals:0, rope:0, sickle:0 }, fold: 0,
    jobs: Object.fromEntries(PEOPLE.map(p => [p.id, p.job])),
    offers: { jabal: [], caravan: [] }, offersAt: -99, caravanUntil: -1, nextCaravan: 16,
    nextRaid: 46, raids: 0, hunger: 0, chron: 0, warned: {}, seen: {}, quest: 0,
    stats: { caught:0, born:0, traded:0, lost:0, felled:0, rebuked:0, prayers:0, warned:0, best:0 },
    phase: 'years', tut: {},
  };
}

export class Sim {
  constructor(state) {
    this.s = state || freshState();
    this.rng = mulberry(this.s.rng);
    this.events = [];
    this._yearInt = Math.floor(this.s.year);
    if (!this.s.offers.jabal.length) this.rollOffers();
  }
  emit(type, data = {}) { this.events.push({ type, ...data }); }
  drain() { const e = this.events; this.events = []; return e; }
  serialize() { this.s.rng = this.rng.state(); return JSON.parse(JSON.stringify(this.s)); }

  // ---- derived values
  get year() { return this.s.year; }
  get yearsLeft() { return Math.max(0, TOTAL_YEARS - this.s.year); }
  get violence() { return clamp((this.s.year - 25) / 165, 0, 1); }
  get stage() { return STAGES[this.s.ark.stage] || null; }
  get arkDone() { return this.s.ark.stage >= STAGES.length; }
  get arkSeaworthy() { return this.s.ark.stage >= 9; }           // pitched without; food may still be short
  get arkProgress() { const tot = STAGES.reduce((a, s) => a + s.labour, 0); let d = 0; for (let i = 0; i < this.s.ark.stage; i++) d += STAGES[i].labour; return (d + (this.stage ? this.s.ark.work : 0)) / tot; }
  get ropeCap() { return ROPE_CAP[this.s.tools.rope]; }
  get axePower() { return 1 + this.s.tools.axe * .65; }
  get gatherPower() { return 1 + this.s.tools.sickle * .6; }
  get netRange() { return 7.5 + this.s.tools.net * 1.6; }
  get netWindow() { return .3 + this.s.tools.net * .07; }
  get walkSpeed() { return 9.4 * (1 + this.s.tools.sandals * .13); }
  herd(id) { return this.s.herds[id] || []; }
  count(id, sex) { const h = this.herd(id); return sex === undefined ? h.length : h.filter(a => a.x === sex).length; }
  hasPair(id) { return this.count(id, 1) > 0 && this.count(id, 0) > 0; }
  get pairs() { return SPECIES.reduce((n, s) => n + (this.hasPair(s.id) ? 1 : 0), 0); }
  get kinds() { return SPECIES.reduce((n, s) => n + (this.count(s.id) ? 1 : 0), 0); }
  get sevens() { return SPECIES.filter(s => s.clean && this.count(s.id) >= 7 && this.hasPair(s.id)).length; }
  herdCap(id) { return SP[id].clean ? 9 : 4; }
  canHouse(id) { return this.count(id) > 0 || this.kinds < FOLDS[this.s.fold].kinds; }
  surplus(id) { const m = this.count(id, 1), f = this.count(id, 0); return Math.max(0, m - 1) + Math.max(0, f - 1); }
  present() { return PEOPLE.filter(p => this.s.year >= p.arrive && (p.leave === undefined || this.s.year < p.leave)); }
  workers(job) { return this.present().filter(p => this.s.jobs[p.id] === job).reduce((a, p) => a + p.able, 0); }

  // ---- resources
  can(cost) { return Object.entries(cost || {}).every(([k, v]) => k === 'beasts' ? this.surplus(v.id) >= v.n : this.s.res[k] >= v - 1e-6); }
  pay(cost) { if (!this.can(cost)) return false; for (const [k, v] of Object.entries(cost || {})) { if (k === 'beasts') for (let i = 0; i < v.n; i++) this.releaseSurplus(v.id); else this.s.res[k] -= v; } return true; }
  gain(k, n) { this.s.res[k] += n; }
  releaseSurplus(id) {
    const h = this.herd(id), m = this.count(id, 1), f = this.count(id, 0), sex = m >= f ? 1 : 0;
    let best = -1; h.forEach((a, i) => { if (a.x === sex && (best < 0 || a.b < h[best].b)) best = i; });
    if (best >= 0) h.splice(best, 1);
  }

  // ---- beasts
  addBeast(id, x, how = 'caught', age = null) {
    if (!this.canHouse(id)) { this.emit('nofold', { id }); return false; }
    const h = this.s.herds[id] || (this.s.herds[id] = []), had = this.hasPair(id);
    const sp = SP[id];
    h.push({ i: this.s.nextId++, x, b: this.s.year - (age ?? sp.life * (.15 + this.rng() * .2)) });
    if (how === 'caught') this.s.stats.caught++;
    if (how === 'born') this.s.stats.born++;
    this.emit(how, { id, x });
    if (!had && this.hasPair(id)) this.emit('pair', { id });
    return true;
  }
  feedNeed() { let f = 0; for (const id in this.s.herds) f += SP[id].feed * this.s.herds[id].length; return f * (this.workers('tend') > 0 ? .75 : 1); }

  _yearTick() {
    const s = this.s, need = this.feedNeed();
    if (need > 0) {
      if (s.res.grain >= need) { s.res.grain -= need; s.hunger = Math.max(0, s.hunger - 2); }
      else {
        s.hunger++; s.res.grain = 0;
        if (s.hunger === 1) this.emit('hungry');
        if (s.hunger > 4) {                                      // hungry beasts stray, never the last pair first
          const pool = Object.keys(s.herds).filter(id => s.herds[id].length).sort((a, b) => this.surplus(b) - this.surplus(a) || SP[b].feed - SP[a].feed);
          if (pool[0]) { const id = pool[0]; if (this.surplus(id)) this.releaseSurplus(id); else s.herds[id].pop(); s.stats.lost++; this.emit('stray', { id }); s.hunger = 2; }
        }
      }
    }
    const tend = this.workers('tend');
    for (const sp of SPECIES) {
      const h = s.herds[sp.id]; if (!h || !h.length) continue;
      const m = h.filter(a => a.x === 1), f = h.filter(a => a.x === 0);
      const grown = a => s.year - a.b >= sp.life * .1;
      if (s.hunger < 2 && m.some(grown) && f.some(grown)) {
        const old = l => l.every(a => s.year - a.b > sp.life * .62);
        if (old(m)) this.addBeast(sp.id, 1, 'born', 0);           // a fed pair always leaves an heir
        else if (old(f)) this.addBeast(sp.id, 0, 'born', 0);
        else if (h.length < this.herdCap(sp.id) && this.rng() < (1 + tend * .3) / sp.breed)
          this.addBeast(sp.id, m.length > f.length ? 0 : f.length > m.length ? 1 : (this.rng() < .5 ? 1 : 0), 'born', 0);
      }
      for (let i = h.length - 1; i >= 0; i--) if (s.year - h[i].b > sp.life) {
        const x = h[i].x; h.splice(i, 1); s.stats.lost++;
        this.emit('died', { id: sp.id, x, last: !this.count(sp.id, x) });
      }
    }
  }

  // ---- ark
  build(labour) {                                                  // returns fraction of labour actually used
    const st = this.stage; if (!st) return 0;
    let l = Math.min(labour, st.labour - this.s.ark.work);
    for (const k of ['wood', 'pitch', 'grain']) if (st[k]) l = Math.min(l, this.s.res[k] / (st[k] / st.labour));
    if (l <= 1e-6) return 0;
    for (const k of ['wood', 'pitch', 'grain']) if (st[k]) this.s.res[k] = Math.max(0, this.s.res[k] - l * st[k] / st.labour);
    this.s.ark.work += l;
    if (this.s.ark.work >= st.labour - 1e-6) { this.s.ark.stage++; this.s.ark.work = 0; this.s.faith = Math.min(100, this.s.faith + 3); this.emit('stage', { stage: st, next: this.stage }); if (this.arkDone) this.emit('arkdone'); }
    return l;
  }
  buildNeeds() { const st = this.stage; if (!st) return null; const left = 1 - this.s.ark.work / st.labour; for (const k of ['wood', 'pitch', 'grain']) if (st[k]) return { k, need: Math.ceil(st[k] * left) }; return null; }

  // ---- tools, folds, trade
  upgrade(t) { const c = TOOLS[t].cost[this.s.tools[t]]; if (!c || !this.pay(this.priced(c))) return false; this.s.tools[t]++; this.emit('tool', { t }); return true; }
  priced(c) { const f = 1 + this.violence * .4, o = {}; for (const k in c) o[k] = Math.ceil(c[k] * f); return o; }
  upgradeFold() { const n = FOLDS[this.s.fold + 1]; if (!n || !this.pay(n.cost)) return false; this.s.fold++; this.emit('fold', { kinds: n.kinds }); return true; }

  rollOffers() {
    const s = this.s; s.offersAt = s.year;
    const lack = SPECIES.filter(sp => !this.hasPair(sp.id));
    const pick = (pool, n) => { const p = [...pool], o = []; while (o.length < n && p.length) o.push(p.splice((this.rng() * p.length) | 0, 1)[0]); return o; };
    const near = lack.filter(k => k.tier <= 2), far = lack.filter(k => k.tier >= 3);
    const jab = pick(near.length ? near : SPECIES.filter(k => k.tier <= 2), 3);
    s.offers.jabal = jab.map(k => this.mkOffer(k, 1));
    s.offers.caravan = pick(far.length ? far : lack.length ? lack : SPECIES, 3).map(k => this.mkOffer(k, .95));
    s.offers.jabal.push({ kind: 'goods', give: { wood: 20 }, get: { grain: 24 } }, { kind: 'goods', give: { grain: 24 }, get: { cord: 10 } });
    s.offers.caravan.push({ kind: 'goods', give: { grain: 30 }, get: { pitch: 14 } }, { kind: 'goods', give: { cord: 10 }, get: { wood: 26 } });
    this.emit('offers');
  }
  mkOffer(k, mul) {
    const m = this.count(k.id, 1), f = this.count(k.id, 0), x = m && !f ? 0 : f && !m ? 1 : this.rng() < .5 ? 1 : 0;
    let v = TIER_VALUE[k.tier] * mul * (1 + this.violence * .5), give = {};
    const rich = SPECIES.filter(sp => sp.tier <= 2 && this.surplus(sp.id) >= 2);
    if (rich.length && this.rng() < .65) { const b = rich[(this.rng() * rich.length) | 0]; give.beasts = { id: b.id, n: 2 }; v -= TIER_VALUE[b.tier] * 1.1; }
    const pays = [['grain', 1], ['wood', 1], ['cord', .4]];
    if (v > 3) { const [r, q] = pays[(this.rng() * 3) | 0]; give[r] = Math.ceil(v * q); }
    return { kind: 'beast', id: k.id, x, give };
  }
  trade(where, i) {
    const o = this.s.offers[where][i]; if (!o || o.done) return false;
    if (o.kind === 'beast' && !this.canHouse(o.id)) { this.emit('nofold', { id: o.id }); return false; }
    if (!this.pay(o.give)) return false;
    if (o.kind === 'beast') { this.addBeast(o.id, o.x, 'traded'); o.done = true; } else for (const k in o.get) this.gain(k, o.get[k]);
    this.s.stats.traded++; return true;
  }
  get caravanHere() { return this.s.year < this.s.caravanUntil; }

  // ---- faith
  addFaith(n) { this.s.faith = clamp(this.s.faith + n, 0, 100); }
  pray(dt) { const f0 = this.s.faith; this.addFaith(dt * 5 * (1 - f0 / 130)); this.s.stats.prayers += dt; return this.s.faith - f0; }
  warn(camp) { if (this.s.year - (this.s.warned[camp] ?? -99) < 9) return false; this.s.warned[camp] = this.s.year; this.addFaith(8); this.s.stats.warned++; return true; }
  get graceKinds() { return Math.floor(this.s.faith / 16); }

  steal(n) { const r = this.s.res, k = ['grain', 'wood', 'cord'].sort((a, b) => r[b] - r[a])[0], q = Math.min(r[k], n); r[k] -= q; return { k, n: Math.round(q) }; }

  // ---- time
  step(dy) {
    const s = this.s; if (s.phase !== 'years') return;
    const y0 = s.year; s.year = Math.min(TOTAL_YEARS, s.year + dy); dy = s.year - y0;
    const ax = this.axePower, gp = this.gatherPower;
    for (const p of this.present()) {
      const j = s.jobs[p.id], q = p.able * dy * WORK_RATE[j];
      if (j === 'wood') s.res.wood += q * (1 + (ax - 1) * .6);
      else if (j === 'grain' || j === 'pitch' || j === 'cord') s.res[j] += q * (1 + (gp - 1) * .6);
      else if (j === 'build') this.build(q * (1 + (ax - 1) * .6));
    }
    while (this._yearInt < Math.floor(s.year)) { this._yearInt++; this._yearTick(); }
    while (s.chron < CHRONICLE.length && s.year >= CHRONICLE[s.chron].y) this.emit('chronicle', { c: CHRONICLE[s.chron++] });
    for (const p of PEOPLE) { if (p.arrive && y0 < p.arrive && s.year >= p.arrive) this.emit('arrive', { p }); if (p.leave && y0 < p.leave && s.year >= p.leave) this.emit('leave', { p }); }
    if (s.year - s.offersAt >= 14) this.rollOffers();
    if (s.year >= s.nextCaravan) { s.caravanUntil = s.year + 11; s.nextCaravan += 27; this.rollOffers(); this.emit('caravan'); }
    if (s.year >= s.nextRaid && s.year < 192) {
      s.raids++; const n = clamp(2 + Math.floor(s.raids * .55), 2, 7), giant = s.year > 92 ? (s.year > 150 ? 2 : 1) : 0;
      s.nextRaid += 17 - this.violence * 4 + this.rng() * 4;
      this.emit('raid', { n, giant, watch: this.workers('watch') });
    }
    if (s.year >= TOTAL_YEARS) { s.phase = 'seven'; this.emit('seven'); }
  }

  // ---- the ending
  missing() { return SPECIES.filter(sp => !this.hasPair(sp.id)); }
  applyGrace() {                                                   // Genesis 6:20: two of every sort shall come unto thee
    const m = this.missing().sort((a, b) => this.count(b.id) - this.count(a.id) || a.tier - b.tier).slice(0, this.graceKinds);
    for (const sp of m) { const h = this.s.herds[sp.id] || (this.s.herds[sp.id] = []); for (const x of [1, 0]) if (!h.some(a => a.x === x)) h.push({ i: this.s.nextId++, x, b: this.s.year - sp.life * .2, g: 1 }); }
    this.s.grace = m.map(k => k.id); return m;
  }
  result() {
    const kinds = this.pairs, sea = this.arkSeaworthy, food = this.arkDone, all = kinds === SPECIES.length;
    const grade = !sea ? 'lost' : all && food ? 'covenant' : kinds >= 24 ? 'faithful' : kinds >= 12 ? 'remnant' : 'few';
    return { sea, food, kinds, total: SPECIES.length, all, grade, sevens: this.sevens, faith: Math.round(this.s.faith), souls: 8, missing: this.missing().map(k => k.id), stats: this.s.stats, grace: this.s.grace || [] };
  }
}
