// Daily challenge, tutorial and match-day cards. Mixed into the UI class.
import { TEAMS, TRAITS } from './sim/teams.js';
import { OFFENCE, DEFENCE, DIFFICULTY } from './sim/config.js';
import { TIMES, VENUES } from './render/env.js';
import { LESSONS } from './lesson.js';
import * as Daily from './daily.js';
import { icon, play } from './icons.js';
import { AIR, LEVEL, SKY } from './menus.js';
import { $, el, add, paint, count, store, sheetRow, tile, chip, goBtn, pic } from './dom.js';

const nm = p => `${p.name} ${p.last}`;
const O = Object.keys(OFFENCE), D = Object.keys(DEFENCE);
const KIND = { point: 'fire', clock: 'clock', hold: 'defense', wind: 'strong', steal: 'block', huck: 'cannon', clean: 'check' };
const CALL = { auto: 'House', vert: 'Vertical', ho: 'Wide', deep: 'Deep', weave: 'Small', man: 'Person', zone: 'Zone', help: 'Help' };

export const Screens = {
  // ------------------------------------------------------------- play calls
  /** Which book is open before this point: offence if receiving, defence if pulling. */
  callKind(g, team) { return g.m.pullTeam === team ? 'd' : 'o'; },
  callPanel(g) {
    const m = g.m, box = $('calls'), on = m.phase === 'lineup' && !g.range && !g.lesson && !g.aiming; box.hidden = !on; if (!on) return;
    const kind = this.callKind(g, g.user), cur = m.calls[g.user][kind], two = m.seats[1] ? m.calls[1][this.callKind(g, 1)] : '', key = kind + cur + two + this.input.device; if (key === this.callKey) return; this.callKey = key; const B = kind === 'o' ? OFFENCE : DEFENCE, list = kind === 'o' ? O : D;
    const row = el('div', 'set'); list.forEach((k, i) => { const b = tile({ art: play(k), name: CALL[k], on: k === cur, aria: `${B[k].name}. ${B[k].note}` }); if (this.input.device === 'mouse') b.prepend(el('kbd', '', i + 1)); b.addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); this.pickCall(i); }); row.append(b); });
    box.replaceChildren(row, el('p', '', `${B[cur].name}. ${B[cur].note}`)); if (two) { const k2 = this.callKind(g, 1); box.append(el('p', 'p2', `Player 2: ${(k2 === 'o' ? OFFENCE : DEFENCE)[two].name}`)); }
  },
  setCall(team, kind, v) { this.game.m.setCall(team, kind, v); if (team === this.game.user) { const c = store.get('calls', {}); c[kind] = v; store.set('calls', c); } },
  pickCall(i) { const g = this.game, kind = this.callKind(g, g.user), k = (kind === 'o' ? O : D)[i]; if (k && g.m.phase === 'lineup' && !g.lesson && !g.range) { this.setCall(g.user, kind, k); this.audio.ui(0); this.callPanel(g); } },
  cycleCall(team, step) { const g = this.game, kind = this.callKind(g, team), L = kind === 'o' ? O : D, i = L.indexOf(g.m.calls[team][kind]); this.setCall(team, kind, L[(i + step + L.length) % L.length]); this.callPanel(g); },

  // ------------------------------------------------------------- fouls
  call(g) { this.foulKey = ''; $('banner').classList.remove('on'); this.foulCard(g); },
  foulCard(g) {
    const m = g.m, c = m.call, box = $('foul'), on = m.phase === 'call' && !!c; box.hidden = !on; if (!on) return; const mine = !!m.seatOf(m.judge), ask = c.step === 'call', key = c.step + m.judge + this.input.device; if (key === this.foulKey) return; this.foulKey = key;
    const how = c.sev > .6 ? 'Heavy contact' : c.sev > .35 ? 'Clear contact' : 'A light touch', who = ask ? c.on : c.by, two = m.seats.length > 1 ? `${m.teams[who.team].name}: ` : ''; const p2 = m.seats[1] && who.team === m.seats[1].team, d = p2 ? this.input.p2.device : this.input.device, K = d === 'pad' ? ['A', 'B'] : p2 ? ['Enter', '.'] : this.input.device === 'touch' ? [] : ['1', '2'];
    const text = `${how}. ${c.by.info.last} on ${c.on.info.last} ${c.k === 'throw' ? 'during the throw' : 'at the catch'}.`; const opts = ask ? [['Call it', 'Ask for the disc back', 'whistle'], ['Play on', 'Turnover stands. Good spirit', 'heart']] : [['Accept', 'They get the disc. Good spirit', 'shake'], ['Contest', 'Back to the thrower', 'again']];
    box.replaceChildren(add(el('h3'), icon('whistle'), el('span', '', ask ? 'Foul?' : 'They call a foul')), el('p', '', two + text)); if (!mine) { box.append(el('p', 'wait', ask ? `${c.on.info.last} decides.` : `${c.by.info.last} decides.`)); return; }
    const row = el('div', 'two'); opts.forEach(([a, b, ic], i) => { const q = tile({ ic, name: a, note: b, cls: i ? '' : 'hot' }); if (K[i]) q.prepend(el('kbd', '', K[i])); q.addEventListener('click', e => { e.stopPropagation(); this.judge(i); }); row.append(q); }); box.append(row);
  },
  judge(i) { const m = this.game.m, c = m.call; if (!c || !m.seatOf(m.judge) || c.t < .25) return; m.decide(c.step === 'call' ? ['call', 'play'][i] : ['accept', 'contest'][i]); if (!m.call) $('foul').hidden = true; },
  ruling(g, e) { const t = g.m.teams[e.team].name, T = { call: `${t} call the foul`, play: `${t} play on`, accept: `${t} accept it. Disc goes back`, contest: `${t} contest. Back to the thrower` }; this.say(T[e.v], 2.6); },

  // ------------------------------------------------------------- line-ups
  star(g, p) { const b = $('star'); b.hidden = !p; if (!p) return; const t = g.m.teams[p.team], tr = TRAITS[p.info.trait]; b.style.setProperty('--p', g.kit[p.team]); b.style.setProperty('--s', this.ink(g.kit[p.team])); b.replaceChildren(el('small', '', t.name), el('b', '', nm(p.info)), el('i', '', p.info.num)); if (tr) b.append(add(el('span'), icon({ burner: 'speed', hands: 'catching' }[p.info.trait] || p.info.trait), el('span', '', `${tr.name}. ${tr.note}`))); b.classList.remove('on'); void b.offsetWidth; b.classList.add('on'); },

  // ------------------------------------------------------------- tutorial
  startLesson() { this.mode = 'lesson'; this.again = () => this.startLesson(); this.show('game'); $('results').hidden = true; $('rangeHud').hidden = true; for (const id of ['bug', 'map', 'who', 'stall', 'calls', 'task']) $(id).hidden = true; $('hint').textContent = ''; $('coach').hidden = false; this.game.startLesson(); },
  coach(L, note = '') { if (!L.step) return; this.coachL = L; this.coachNote = note; const s = L.step, b = $('coach'), d = this.input.device, dots = el('div', 'dots'); for (let i = 0; i < LESSONS; i++) dots.append(el('i', i < L.i ? 'done' : i === L.i ? 'now' : '')); const skip = el('button', '', 'Skip'); skip.onclick = () => L.next(); const top = el('div', 'hd'); top.append(el('b', '', s.name), el('span', '', s.need > 1 ? `${L.got} of ${s.need}` : ''), skip); b.replaceChildren(dots, top, el('p', '', s.say[d])); if (note) b.append(el('p', 'note', note)); $('hint').textContent = ''; },
  lessonOver() { store.set('taught', true); $('coach').hidden = true; this.closeHud(); const b = $('resBody'); b.replaceChildren(add(el('h2'), icon('learn'), el('span', '', 'You are ready')), add(el('div', 'earn'), [['tap', 'Pass'], ['curve', 'Curve'], ['cannon', 'Go deep'], ['catch', 'Catch'], ['guard', 'Read'], ['block', 'Block'], ['dive', 'Dive']].map(([i, t]) => add(el('div', 'hit'), icon(i), el('small', '', t))))); b.append(sheetRow(['Rookie match', () => { this.pick.diff = 'rookie'; this.pick.target = 3; store.set('quick', this.pick); this.startQuick(); }], ['Menu', () => this.home()])); this.game.state = 'post'; this.game.t = 0; $('results').hidden = false; },

  // ------------------------------------------------------------- daily
  buildDaily() {
    const key = Daily.today(), s = Daily.daily(key), rec = store.get('daily', {}), r = rec[key], n = Daily.streak(rec, key), c = s.cfg, w = Math.hypot(c.wind.x, c.wind.z), air = w < .8 ? 'calm' : w < 4.5 ? 'light' : 'strong', D = new Date();
    const card = add(paint(el('div', 'fixture day'), c.teams[0]), pic(c.venue), add(el('div', 'in'), add(el('div', 'hd'), el('b', '', D.toLocaleDateString(undefined, { weekday: 'long', day: 'numeric', month: 'long' })), el('small', '', VENUES[c.venue].name)), add(el('div', 'chal'), icon(KIND[s.id]), add(el('span', 'tx'), el('strong', '', s.name), el('p', '', s.text))), add(el('div', 'chips'), chip('squad', c.teams[0].name, 'Your club'), chip(c.time, TIMES[c.time].name, SKY[c.time]), chip(air, w.toFixed(0) + ' m/s', AIR[air][1]), chip(c.difficulty, DIFFICULTY[c.difficulty].name, LEVEL[c.difficulty]))), goBtn(r?.won ? 'Play it again' : r ? 'Try again' : 'Play', () => this.startDaily(), r?.won ? 'again' : 'play'));
    const week = el('ol', 'week'); for (let i = 6; i >= 0; i--) { const d = new Date(D.getFullYear(), D.getMonth(), D.getDate() - i), q = rec[Daily.today(d)]; week.append(add(el('li', (q?.won ? 'w' : q ? 'l' : '') + (i ? '' : ' now')), icon(q?.won ? 'check' : q ? 'cross' : 'disc'), el('small', '', d.toLocaleDateString(undefined, { weekday: 'short' })))); }
    $('dailyBody').replaceChildren(card, add(el('section'), add(el('h3'), icon('fire'), el('span', '', n ? `${count(n, 'day')} in a row` : 'Win today to start a streak')), week), el('p', 'sub', r?.won ? `Done in ${count(r.tries, 'try', 'tries')}. A new one arrives tomorrow.` : 'The same challenge for everyone. Try as often as you like.'));
  },
  dailyNote() { const key = Daily.today(), s = Daily.daily(key), r = store.get('daily', {})[key]; return r?.won ? `${s.name}: done` : s.name; },
  startDaily() { const s = Daily.daily(Daily.today()); this.launch({ ...s.cfg, task: new Daily.Task(s) }, () => this.startDaily(), 'daily'); },
  taskHud(g) { const t = $('task'), T = g.task, m = g.m; t.hidden = !T; if (!T) return; const left = m.limit ? Math.max(0, Math.ceil(m.limit - m.clock)) : 0, s = `${T.spec.goal}${m.limit ? `. ${Math.floor(left / 60)}:${String(left % 60).padStart(2, '0')}` : ''}${T.spec.count ? `: ${T.s.n} of ${T.spec.count}` : ''}`; if (t.textContent !== s) t.textContent = s; t.classList.toggle('hot', !!m.limit && left <= 10); },
  taskOver(g, won) { const key = g.task.spec.key, rec = Daily.log(store.get('daily', {}), key, won); store.set('daily', rec); this.closeHud(); const n = Daily.streak(rec, key), b = $('resBody'); b.replaceChildren(add(el('h2'), icon(won ? 'thumb' : KIND[g.task.spec.id]), el('span', '', won ? 'Challenge won' : 'Not this time')), el('p', 'lead', g.task.spec.goal), add(el('div', 'chips wide'), chip('again', count(rec[key].tries, 'try', 'tries')), chip('fire', count(n, 'day') + ' in a row')), sheetRow([won ? 'Play it again' : 'Try again', () => this.startDaily(), 'again'], ['Menu', () => this.home()])); setTimeout(() => { if (g.state === 'post') $('results').hidden = false; }, 1500); },

};
