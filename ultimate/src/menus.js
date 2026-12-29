// Match set-up, settings, controls and the cup, in pictures and icons. Mixed into the UI class.
import { TEAMS, roster, teamRating } from './sim/teams.js';
import { DIFFICULTY } from './sim/config.js';
import { TIMES, VENUES } from './render/env.js';
import { portrait } from './portraits.js';
import { icon, crest } from './icons.js';
import * as Cup from './cup.js';
import { $, el, add, paint, store, tile, choose, chip, meter, goBtn, backBtn, pic } from './dom.js';

const CREDITS = [
  ['Movement', 'The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.'],
  ['People', 'MakeHuman and MPFB (CC0). Shoes by punkduck (CC BY).'],
  ['Places', 'Photographs and scans from Poly Haven (CC0).'],
  ['Sideline props', 'Drawn from words by LCM Dreamshaper v7, then turned into 3D models by TripoSR (both MIT).'],
  ['Commentary', 'Spoken by Kokoro, an open voice model (Apache 2.0). Both voices are computer made.'],
  ['Crowd and effects', 'Made from written descriptions by MOSS-SoundEffect v2 from OpenMOSS (Apache 2.0).'],
  ['Engine and type', 'three.js (MIT). Archivo (SIL Open Font License).'],
];
export const WHERE = { stadium: 'Full house, true bounce', beach: 'Soft sand, slower legs', park: 'City trees, gentle air', campus: 'Fast track-side turf' };
export const SKY = { day: 'Clear and bright', golden: 'Low, warm sun', night: 'Under the lights', rain: 'Wet disc, more drops' };
export const AIR = { calm: ['Calm', 'It flies true'], light: ['Breeze', 'A little drift'], strong: ['Gale', 'Bends every throw'] };
export const LEVEL = { rookie: 'Gives you space', club: 'Marks you well', elite: 'Punishes mistakes' };
const LONG = { 3: '4 minutes', 5: '6 minutes', 7: '9 minutes', 11: '14 minutes' };

export const Menus = {
  faceOf(team, info, mood) { return portrait(this.game.r, team, info, mood); },
  /** The next match: where it is, who it is against and what to expect. */
  matchCard({ venue, time, wind, difficulty, target, teams, title, action, go, names }) {
    const c = el('div', 'fixture'), vs = el('div', 'vs'); teams.forEach((t, i) => { if (i) vs.append(el('i', '', 'v')); vs.append(add(paint(el('div', 'side'), t), crest(t), el('b', '', names?.[i] ?? t.name))); });
    const chips = add(el('div', 'chips'), chip(time, TIMES[time].name, SKY[time]), chip(wind, AIR[wind][0], AIR[wind][1]), chip(difficulty, DIFFICULTY[difficulty].name, LEVEL[difficulty]), target < 50 && chip('flag', 'To ' + target, 'First to ' + target)); return add(c, pic(venue), add(el('div', 'in'), add(el('div', 'hd'), el('b', '', title), el('small', '', VENUES[venue].name)), vs, chips), go && goBtn(action || 'Play', go));
  },
  buildQuick() {
    const p = this.pick, two = this.two, set = k => v => { p[k] = v; store.set('quick', p); }; if (!this.game) return;
    $('quickName').textContent = two ? 'Two players' : 'Quick match'; const pads = navigator.getGamepads ? [...navigator.getGamepads()].filter(q => q?.connected).length : 0; $('twoNote').hidden = !two;
    if (two) { const P = pads > 1 ? [['pad', 'Player 1', 'First gamepad'], ['pad', 'Player 2', 'Second gamepad']] : [['mouse', 'Player 1', 'Mouse to throw, W A S D to run'], pads ? ['pad', 'Player 2', 'Gamepad'] : ['keys', 'Player 2', 'Arrows to run, Enter to pass, full stop to block, comma to switch, right Shift to sprint']]; $('twoNote').replaceChildren(...P.map(([ic, n, t]) => add(el('div', 'line'), icon(ic), add(el('span', 'tx'), el('b', '', n), el('small', '', t))))); }
    const side = (id, key, who) => {
      const t = TEAMS[p[key]], b = paint($(id), t), star = roster(t)[3], ar = (ic, d, lab) => { const q = add(el('button', 'ar'), icon(ic)); q.setAttribute('aria-label', lab); q.onclick = () => { const o = key === 'a' ? 'b' : 'a'; do p[key] = (p[key] + d + 8) % 8; while (p[key] === p[o]); store.set('quick', p); side(id, key, who); $(id).querySelectorAll('.ar')[d < 0 ? 0 : 1].focus(); }; return q; };
      b.replaceChildren(this.faceOf(t, star), add(el('div', 'nm'), add(el('div', 'hd'), crest(t), add(el('span'), el('small', '', who), el('strong', '', t.name))), el('p', '', t.style)), add(el('div', 'mt'), meter('speed', 'Speed', (t.speed - .5) / .45), meter('throwing', 'Throwing', (t.throwing - .5) / .45), meter('defense', 'Defence', (t.defense - .5) / .45)), add(el('div', 'ars'), ar('back', -1, 'Previous club'), ar('next', 1, 'Next club')));
    };
    side('pickA', 'a', two ? 'Player 1' : 'You'); side('pickB', 'b', two ? 'Player 2' : 'Opponent');
    $('quickOpts').replaceChildren(...[choose('Where', Object.keys(VENUES).map(k => [k, { img: k, name: VENUES[k].name, note: WHERE[k] }]), p.venue, set('venue'), 'pics'), !two && choose('Opposition', Object.keys(DIFFICULTY).map(k => [k, { ic: k, name: DIFFICULTY[k].name, note: LEVEL[k] }]), p.diff, set('diff')), choose('Sky', Object.keys(TIMES).map(k => [k, { ic: k, name: TIMES[k].name, note: SKY[k] }]), p.time, set('time')), choose('Wind', Object.keys(AIR).map(k => [k, { ic: k, name: AIR[k][0], note: AIR[k][1] }]), p.wind, set('wind')), choose('First to', [3, 5, 7, 11].map(k => [k, { big: k, note: LONG[k] }]), p.target, set('target'))].filter(Boolean));
  },
  buildSettings() {
    const s = this.s, save = () => store.set('settings', s), row = (ic, name, note, ctl) => add(el('div', 'set1'), icon(ic), add(el('span', 'tx'), el('b', '', name), el('small', '', note)), ctl);
    const seg = (ic, name, note, opts, val, f) => { const d = el('div', 'seg'); d.setAttribute('role', 'group'); d.setAttribute('aria-label', name); for (const [k, n, i] of opts) { const b = add(el('button'), i && icon(i), el('span', '', n)); b.setAttribute('aria-pressed', k === val); b.onclick = () => { for (const o of d.children) o.setAttribute('aria-pressed', o === b); f(k); save(); }; d.append(b); } return row(ic, name, note, d); };
    const sl = (ic, n, note, k) => { const i = el('input'); i.type = 'range'; i.min = 0; i.max = 1; i.step = .05; i.value = s.vol[k]; i.id = 'vol-' + k; i.setAttribute('aria-label', n); i.oninput = () => { s.vol[k] = +i.value; this.audio?.setVolumes(s.vol); save(); }; return row(ic, n, note, i); }; const sw = [[true, 'On', 'check'], [false, 'Off', 'cross']];
    $('setOpts').replaceChildren(add(el('section'), el('h3', '', 'Picture'), seg('graphics', 'Graphics', 'Low is smoothest', [['auto', 'Auto', 'auto'], ['low', 'Low', 'rookie'], ['medium', 'Mid', 'club'], ['high', 'High', 'elite']], s.quality, v => this.game.setQuality(v)), seg('camera', 'Camera', 'Where you watch from', [['behind', 'Behind', 'user'], ['broadcast', 'Sideline', 'eye']], s.camera, v => { s.camera = v; this.game.dir.mode = v; }), seg('replay', 'Goal replays', 'See it again', sw, s.replays, v => { s.replays = v; }), seg('quake', 'Camera shake', 'On big plays', [[false, 'On', 'check'], [true, 'Off', 'cross']], s.reduceMotion, v => { s.reduceMotion = v; })),
      add(el('section'), el('h3', '', 'Feel'), seg('assist', 'Throw assist', 'Leads your runner for you', [['full', 'Full'], ['light', 'Light'], ['off', 'Off']], s.assist, v => { s.assist = v; }), seg('buzz', 'Vibration', 'On phones that have it', sw, s.haptics, v => { s.haptics = v; this.game.buzz(30); })), add(el('section'), el('h3', '', 'Sound'), sl('volume', 'Overall', 'Everything', 'master'), sl('fans', 'Crowd', 'Cheers and murmur', 'crowd'), sl('disc', 'On the field', 'Disc, steps, whistle', 'sfx'), sl('voice', 'Commentary', 'Two voices in the booth', 'voice'), sl('music', 'Music', 'In the menus', 'music')), add(el('section'), el('h3', '', 'Credits'), ...CREDITS.map(([n, t]) => add(el('p', 'credit'), el('b', '', n), el('span', '', t)))));
  },
  keys() {
    const d = this.input.device, K = {
      mouse: { o: [['hold', 'Hold left click', 'Wind up and aim. Let go to throw'], ['curve', 'A or D while aiming', 'Bend it left or right'], ['up', 'W while aiming', 'Float it higher'], ['hammer', 'Right click', 'Hammer, over the top'], ['fake', 'Q', 'Pump fake']], d: [['sprint', 'W A S D', 'Run. Shift to sprint'], ['block', 'Space or click', 'Block or dive. Jumps when it is high'], ['guard', 'Hold Space', 'Guard and read the thrower'], ['catch', 'Space at the ring', 'Time your catch'], ['swap', 'E', 'Switch defender'], ['camera', 'C', 'Change camera'], ['clock', 'Esc', 'Pause']] },
      pad: { o: [['hold', 'Hold A', 'Aim with the right stick. Let go to throw'], ['curve', 'Left stick while aiming', 'Bend and float it'], ['hammer', 'X', 'Hammer, over the top'], ['fake', 'LB', 'Pump fake']], d: [['sprint', 'Left stick', 'Run. RT to sprint'], ['block', 'B', 'Block or dive. Jumps when it is high'], ['guard', 'Hold B', 'Guard and read the thrower'], ['catch', 'B at the ring', 'Time your catch'], ['swap', 'Y', 'Switch defender'], ['clock', 'Start', 'Pause']] },
      touch: { o: [['tap', 'Tap a teammate', 'A quick pass into their stride'], ['swipe', 'Swipe', 'Throw that way. Swipe hard to go deep'], ['curve', 'Curved swipe', 'Bend it round a defender'], ['hold', 'Hold and drag', 'Aim, then lift to throw'], ['edge', 'Tap an edge number', 'Pass to someone off-screen'], ['hammer', 'Hammer', 'Throw over the top'], ['fake', 'Fake', 'Move the defender off you']], d: [['stick', 'Left stick', 'Run. Push all the way to sprint'], ['block', 'Block / Dive', 'Jumps by itself when it is high'], ['guard', 'Hold Block / Dive', 'Guard and read the thrower'], ['catch', 'Catch', 'Press as the ring closes'], ['swap', 'Switch', 'Change defender']] },
    }[d], card = ([ic, a, b]) => add(el('div', 'line'), icon(ic), add(el('span', 'tx'), el('b', '', a), el('small', '', b)));
    const pull = { mouse: 'Point, then click. The lime ring is where it lands', pad: 'Move the ring, then press A', touch: 'Swipe up, or drag the lime ring and press Pull' }[d]; $('keysO').replaceChildren(...K.o.map(card), card(['pull', 'Throw off', pull])); $('keysD').replaceChildren(...K.d.map(card));
  },

  // ------------------------------------------------------------- cup
  buildCup() {
    const c = store.get('cup', null), b = $('cupBody'), pickOne = () => { const g = el('div', 'clubs'); TEAMS.forEach((t, i) => g.append(add(paint(tile({ team: t, name: t.name, note: t.style, go: () => { store.set('cup', Cup.create(i)); this.buildCup(); } }), t), chip('star', teamRating(t), 'Team rating')))); return g; };
    if (!c || c.done) { const hd = add(el('div', 'hero'), pic('cup'), add(el('div', 'in'), el('strong', '', c?.done ? (c.won ? 'Champions' : 'Knocked out') : 'Pick your club'), el('p', '', c?.done ? (c.won ? `${TEAMS[c.me].name} lift the cup. Defend it, or take another club.` : `${TEAMS[c.me].name} fell in the ${Cup.ROUNDS[c.round].name.toLowerCase()}. Go again.`) : 'Eight clubs, three rounds, one cup.'))); b.replaceChildren(hd, pickOne()); return; }
    const R = Cup.ROUNDS[c.round], opp = TEAMS[Cup.opponent(c)], br = el('div', 'bracket'); Cup.ROUNDS.forEach((Q, r) => { const box = el('div', 'ties'), n = 4 >> r; for (let i = 0; i < n; i++) { const tie = c.ties[r]?.[i], e = el('div', 'tie'); if (tie && (tie.a === c.me || tie.b === c.me)) e.classList.add('me'); for (const k of ['a', 'b']) { const t = tie ? TEAMS[tie[k]] : null, d = add(el('div'), t ? crest(t) : el('span', 'none', '?'), add(el('span', 'ab'), el('span', 'lg1', t ? t.name : 'To come'), el('span', 'sm1', t ? t.abbr : '')) , el('b', '', tie?.s ? tie.s[k === 'a' ? 0 : 1] : '')); if (tie?.s && (tie.s[0] > tie.s[1]) !== (k === 'a')) d.className = 'out'; e.append(d); } box.append(e); } br.append(add(el('div', r === c.round ? 'now' : ''), add(el('h3'), icon(r === 2 ? 'cup' : 'flag'), el('span', '', Q.name)), box)); });
    b.replaceChildren(this.matchCard({ venue: R.venue, time: R.time, wind: R.wind, difficulty: R.diff, target: R.target, teams: [TEAMS[c.me], opp], title: R.name, go: () => this.playCup() }), br, add(el('div', 'row'), backBtn('Start over', () => { store.set('cup', null); this.buildCup(); }, 'again')));
  },
  playCup() { const c = store.get('cup', null), R = Cup.ROUNDS[c.round]; this.launch({ teams: [TEAMS[c.me], TEAMS[Cup.opponent(c)]], userTeam: 0, difficulty: R.diff, target: R.target, time: R.time, rain: R.time === 'rain', wind: this.windFor(R.wind, c.seed + c.round), venue: R.venue, trophy: c.round === 2, gust: .2 }, () => this.playCup(), 'cup'); },
  /** One line for the menu tile that says where you left off. */
  menuNotes() {
    const c = store.get('career', null), k = store.get('cup', null), best = store.get('best', 0); const set = (go, t) => { const e = document.querySelector(`#menu [data-go=${go}] small`); if (e && t) e.textContent = t; };
    set('career', c?.squad ? `${c.name}, season ${c.season}` : 'Build a club from nothing'); set('cup', k && !k.done ? `${Cup.ROUNDS[k.round].name} next` : 'Three rounds, one trophy'); set('daily', this.dailyNote()); set('range', best ? `Best ${best}` : 'Beat 75 seconds');
  },
};
