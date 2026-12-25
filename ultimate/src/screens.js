// Career, daily challenge, tutorial and match-day cards. Mixed into the UI class.
import { TEAMS, TRAITS } from './sim/teams.js';
import { OFFENCE, DEFENCE, DIFFICULTY } from './sim/config.js';
import { TIMES, VENUES } from './render/env.js';
import { LESSONS } from './lesson.js';
import * as Career from './career.js';
import * as Daily from './daily.js';
import { $, el, paint, count, store, sheetRow } from './dom.js';

const nm = p => `${p.name} ${p.last}`;
const O = Object.keys(OFFENCE), D = Object.keys(DEFENCE);
const WIND = { calm: 'no wind', light: 'light wind', strong: 'strong wind' };

export const Screens = {
  // ------------------------------------------------------------- play calls
  /** Which book is open before this point: offence if receiving, defence if pulling. */
  callKind(g, team) { return g.m.pullTeam === team ? 'd' : 'o'; },
  callPanel(g) {
    const m = g.m, box = $('calls'), on = m.phase === 'lineup' && !g.range && !g.lesson && !g.aiming; box.hidden = !on; if (!on) return;
    const kind = this.callKind(g, g.user), cur = m.calls[g.user][kind], two = m.seats[1] ? m.calls[1][this.callKind(g, 1)] : '', key = kind + cur + two + this.input.device; if (key === this.callKey) return; this.callKey = key; const B = kind === 'o' ? OFFENCE : DEFENCE, list = kind === 'o' ? O : D;
    const row = el('div', 'set'); list.forEach((k, i) => { const b = el('button', '', B[k].name); if (this.input.device === 'mouse') b.prepend(el('kbd', '', i + 1)); b.setAttribute('aria-pressed', k === cur); b.addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); this.pickCall(i); }); row.append(b); });
    box.replaceChildren(el('b', '', kind === 'o' ? 'Call the offence' : 'Call the defence'), row, el('p', '', B[cur].note)); if (two) { const k2 = this.callKind(g, 1); box.append(el('p', 'p2', `Player 2: ${(k2 === 'o' ? OFFENCE : DEFENCE)[two].name}`)); }
  },
  setCall(team, kind, v) { this.game.m.setCall(team, kind, v); if (team === this.game.user) { const c = store.get('calls', {}); c[kind] = v; store.set('calls', c); } },
  pickCall(i) { const g = this.game, kind = this.callKind(g, g.user), k = (kind === 'o' ? O : D)[i]; if (k && g.m.phase === 'lineup' && !g.lesson && !g.range) { this.setCall(g.user, kind, k); this.audio.ui(0); this.callPanel(g); } },
  cycleCall(team, step) { const g = this.game, kind = this.callKind(g, team), L = kind === 'o' ? O : D, i = L.indexOf(g.m.calls[team][kind]); this.setCall(team, kind, L[(i + step + L.length) % L.length]); this.callPanel(g); },

  // ------------------------------------------------------------- fouls
  call(g) { this.foulKey = ''; $('banner').classList.remove('on'); this.foulCard(g); },
  foulCard(g) {
    const m = g.m, c = m.call, box = $('foul'), on = m.phase === 'call' && !!c; box.hidden = !on; if (!on) return; const mine = !!m.seatOf(m.judge), ask = c.step === 'call', key = c.step + m.judge + this.input.device; if (key === this.foulKey) return; this.foulKey = key;
    const how = c.sev > .6 ? 'Heavy contact' : c.sev > .35 ? 'Clear contact' : 'A light touch', who = ask ? c.on : c.by, two = m.seats.length > 1 ? `${m.teams[who.team].name}: ` : ''; const p2 = m.seats[1] && who.team === m.seats[1].team, d = p2 ? this.input.p2.device : this.input.device, K = d === 'pad' ? ['A', 'B'] : p2 ? ['Enter', '.'] : this.input.device === 'touch' ? [] : ['1', '2'];
    const text = `${how}. ${c.by.info.last} on ${c.on.info.last} ${c.k === 'throw' ? 'during the throw' : 'at the catch'}.`; const opts = ask ? [['Call the foul', 'Ask for the disc back'], ['Play on', 'The turnover stands. Good spirit']] : [['Accept it', 'They get the disc. Good spirit'], ['Contest', 'Disc goes back to the thrower']];
    box.replaceChildren(el('h3', '', ask ? 'Foul?' : 'They call a foul'), el('p', '', two + text)); if (!mine) { box.append(el('p', 'wait', ask ? `${c.on.info.last} decides.` : `${c.by.info.last} decides.`)); return; }
    const row = el('div', 'two'); opts.forEach(([a, b], i) => { const q = el('button', i ? 'back' : 'go'); if (K[i]) q.append(el('kbd', '', K[i])); q.append(el('b', '', a), el('span', '', b)); q.addEventListener('click', e => { e.stopPropagation(); this.judge(i); }); row.append(q); }); box.append(row);
  },
  judge(i) { const m = this.game.m, c = m.call; if (!c || !m.seatOf(m.judge) || c.t < .25) return; m.decide(c.step === 'call' ? ['call', 'play'][i] : ['accept', 'contest'][i]); if (!m.call) $('foul').hidden = true; },
  ruling(g, e) { const t = g.m.teams[e.team].name, T = { call: `${t} call the foul`, play: `${t} play on`, accept: `${t} accept it. Disc goes back`, contest: `${t} contest. Back to the thrower` }; this.say(T[e.v], 2.6); },

  // ------------------------------------------------------------- line-ups
  star(g, p) { const b = $('star'); b.hidden = !p; if (!p) return; const t = g.m.teams[p.team], tr = TRAITS[p.info.trait]; b.style.setProperty('--p', g.kit[p.team]); b.style.setProperty('--s', this.ink(g.kit[p.team])); b.replaceChildren(el('small', '', t.name), el('b', '', nm(p.info)), el('i', '', p.info.num)); if (tr) b.append(el('span', '', `${tr.name}. ${tr.note}.`)); b.classList.remove('on'); void b.offsetWidth; b.classList.add('on'); },

  // ------------------------------------------------------------- tutorial
  startLesson() { this.mode = 'lesson'; this.again = () => this.startLesson(); this.show('game'); $('results').hidden = true; $('rangeHud').hidden = true; for (const id of ['bug', 'map', 'who', 'stall', 'calls', 'task']) $(id).hidden = true; $('hint').textContent = ''; $('coach').hidden = false; this.game.startLesson(); },
  coach(L, note = '') { if (!L.step) return; this.coachL = L; this.coachNote = note; const s = L.step, b = $('coach'), d = this.input.device, dots = el('div', 'dots'); for (let i = 0; i < LESSONS; i++) dots.append(el('i', i < L.i ? 'done' : i === L.i ? 'now' : '')); const skip = el('button', '', 'Skip'); skip.onclick = () => L.next(); const top = el('div', 'hd'); top.append(el('b', '', s.name), el('span', '', s.need > 1 ? `${L.got} of ${s.need}` : ''), skip); b.replaceChildren(dots, top, el('p', '', s.say[d])); if (note) b.append(el('p', 'note', note)); $('hint').textContent = ''; },
  lessonOver() { store.set('taught', true); $('coach').hidden = true; this.closeHud(); const b = $('resBody'); b.replaceChildren(el('h2', '', 'You are ready'), el('p', 'lead', 'Pass, curve, go deep, time the catch, read the thrower, block and dive. That is the whole game. Try a first match against a rookie side.')); b.append(sheetRow(['Play a rookie match', () => { this.pick.diff = 'rookie'; this.pick.target = 3; store.set('quick', this.pick); this.startQuick(); }], ['Main menu', () => this.home()])); this.game.state = 'post'; this.game.t = 0; $('results').hidden = false; },

  // ------------------------------------------------------------- daily
  buildDaily() {
    const key = Daily.today(), s = Daily.daily(key), rec = store.get('daily', {}), r = rec[key], n = Daily.streak(rec, key), b = $('dailyBody'), c = s.cfg, w = Math.hypot(c.wind.x, c.wind.z); const card = paint(el('div', 'day'), c.teams[0]); card.append(el('small', '', new Date().toLocaleDateString(undefined, { weekday: 'long', day: 'numeric', month: 'long' })), el('strong', '', s.name), el('p', '', s.text), el('p', '', `You play as ${c.teams[0].name}. ${VENUES[c.venue].name}, ${TIMES[c.time].name.toLowerCase()}, wind ${w.toFixed(0)} m/s, ${DIFFICULTY[c.difficulty].name.toLowerCase()} opposition.`));
    b.replaceChildren(card, el('p', 'lead', r?.won ? `Done, in ${count(r.tries, 'try', 'tries')}. A new one arrives tomorrow.` : r ? `${count(r.tries, 'try', 'tries')} so far today. Keep going.` : 'Everyone gets the same challenge today. Try it as often as you like.'), el('p', 'lead', n ? `Streak: ${count(n, 'day')}` : 'Win today to start a streak.'), sheetRow([r?.won ? 'Play it again' : 'Play', () => this.startDaily()]));
  },
  startDaily() { const s = Daily.daily(Daily.today()); this.launch({ ...s.cfg, task: new Daily.Task(s) }, () => this.startDaily(), 'daily'); },
  taskHud(g) { const t = $('task'), T = g.task, m = g.m; t.hidden = !T; if (!T) return; const left = m.limit ? Math.max(0, Math.ceil(m.limit - m.clock)) : 0, s = `${T.spec.goal}${m.limit ? `. ${Math.floor(left / 60)}:${String(left % 60).padStart(2, '0')}` : ''}${T.spec.count ? `: ${T.s.n} of ${T.spec.count}` : ''}`; if (t.textContent !== s) t.textContent = s; t.classList.toggle('hot', !!m.limit && left <= 10); },
  taskOver(g, won) { const key = g.task.spec.key, rec = Daily.log(store.get('daily', {}), key, won); store.set('daily', rec); this.closeHud(); const n = Daily.streak(rec, key), b = $('resBody'); b.replaceChildren(el('h2', '', won ? 'Challenge won' : 'Not this time'), el('p', 'lead', won ? `${g.task.spec.name}, in ${count(rec[key].tries, 'try', 'tries')}. Streak: ${count(n, 'day')}.` : `${g.task.spec.goal}. You can try again as often as you like today.`), sheetRow([won ? 'Play it again' : 'Try again', () => this.startDaily()], ['Main menu', () => this.home()])); setTimeout(() => { if (g.state === 'post') $('results').hidden = false; }, 1500); },

  // ------------------------------------------------------------- career
  buildCareer() {
    const b = $('careerBody'), c = store.get('career', null); if (!c) return this.foundClub(b); const save = n => { store.set('career', n); this.buildCareer(); }, f = Career.next(c), opp = TEAMS[f.opp], T = Career.team(c), kids = [];
    if (c.last) { const l = c.last, p = el('p', 'lead news'); p.textContent = `${l.won ? 'Beat' : 'Lost to'} ${TEAMS[l.opp].name} ${l.score[0]} to ${l.score[1]}. Earned ${l.coins} coins${l.fair ? ` (${l.fair} for good spirit)` : ''} and ${count(l.points, 'training point')}.${l.season ? ` ${l.season}. Season ${c.season} starts now.` : ''}`; kids.push(p); }
    const card = paint(el('div', 'fix'), opp), info = el('div'); info.append(el('small', '', `Season ${c.season}. ${f.name}`), el('strong', '', opp.name), el('p', '', `${VENUES[f.venue].name}, ${TIMES[f.time].name.toLowerCase()}, ${WIND[f.wind]}. First to ${f.target}. ${DIFFICULTY[f.difficulty].name}.`)); const go = el('button', 'go', 'Play'); go.onclick = () => this.playCareer(); card.append(info, go);
    const purse = el('div', 'purse'); for (const [v, w] of [[c.coins, 'coins'], [c.points, 'training points'], [Career.overall(avg(T.squad)), 'team rating'], [c.titles, c.titles === 1 ? 'title' : 'titles']]) { const d = el('div'); d.append(el('b', '', v), el('span', '', w)); purse.append(d); } kids.push(card, purse);
    const cols = el('div', 'cols'), sq = el('section'), side = el('section'); sq.append(el('h3', '', 'Squad'), el('p', 'sub', c.points ? 'Open a player to train them. The first three are your handlers.' : 'Open a player to swap them in or out. The first three are your handlers.'));
    c.squad.forEach((p, i) => { if (i === 7) sq.append(el('p', 'sub', 'On the bench')); sq.append(this.playerRow(c, p, i, save)); });
    const tb = el('table'), hd = el('tr'); for (const h of ['Club', 'Won', 'Lost', '+/-']) hd.append(el('th', '', h)); tb.append(hd); Career.standings(c).forEach((s, i) => { const r = el('tr', (s.me ? 'star' : '') + (i === 3 ? ' cut' : '')); for (const v of [`${i + 1}  ${s.name}`, s.w, s.l, s.d > 0 ? '+' + s.d : s.d]) r.append(el('td', '', v)); tb.append(r); }); side.append(el('h3', '', 'League'), el('p', 'sub', 'Top four reach the semi-finals.'), tb, el('h3', '', 'Free agents'), el('p', 'sub', c.squad.length >= 12 ? 'Your squad is full at 12. Release someone to sign more.' : 'New faces after every league game.'));
    for (const p of c.market) { const r = el('div', 'agent'), w = el('div'), cost = Career.price(p), q = el('button', 'back', `Sign, ${cost}`); q.disabled = c.coins < cost || c.squad.length >= 12; q.setAttribute('aria-label', `Sign ${nm(p)} for ${cost} coins`); q.onclick = () => save(Career.sign(c, p.id)); w.append(el('b', '', nm(p)), el('span', '', `${p.handler ? 'Handler' : 'Cutter'}, ${best(p)}${p.trait ? '. ' + TRAITS[p.trait].name : ''}`)); r.append(el('em', '', Career.overall(p)), w, q); side.append(r); }
    cols.append(sq, side); const end = el('button', 'back quiet', this.sure ? 'Tap again to delete this club' : 'Start a new club'); end.onclick = () => { if (this.sure) { this.sure = false; save(null); return; } this.sure = true; end.textContent = 'Tap again to delete this club'; setTimeout(() => { this.sure = false; end.textContent = 'Start a new club'; }, 3500); }; kids.push(cols, end); const y = $('career').scrollTop; b.replaceChildren(...kids); $('career').scrollTop = y;
  },
  playerRow(c, p, i, save) {
    const open = this.openP === p.id, w = el('div', 'pl' + (open ? ' open' : '')), h = el('button', 'rowb'), t = p.trait && TRAITS[p.trait]; h.setAttribute('aria-expanded', open); h.append(el('em', '', Career.overall(p)), el('b', '', nm(p)), el('span', '', t ? t.name : p.handler ? 'Handler' : 'Cutter')); h.onclick = () => { this.openP = open ? null : p.id; this.swapA = null; this.buildCareer(); };
    if (this.swapA != null && this.swapA !== i) { const s = el('button', 'back sw', 'Swap'); s.setAttribute('aria-label', `Swap with ${nm(p)}`); s.onclick = () => { const a = this.swapA; this.swapA = null; this.openP = null; save(Career.swap(c, a, i)); }; w.append(h, s); w.classList.add('pick2'); return w; } w.append(h); if (!open) return w;
    const g = el('div', 'skills'); for (const [k, n] of Career.SKILLS) { const bar = el('div', 'sb'), f = el('i'); f.style.width = p[k] * 100 + '%'; bar.append(f); const u = el('button', '', '+'); u.disabled = !Career.canTrain(c, p, k); u.setAttribute('aria-label', `Train ${n.toLowerCase()}`); u.onclick = () => save(Career.train(c, p.id, k)); g.append(el('span', '', n), bar, el('em', '', Math.round(p[k] * 100)), u); } w.append(g); if (t) w.append(el('p', 'sub', `${t.name}: ${t.note.toLowerCase()}.`));
    const row = el('div', 'row'), sw = el('button', 'back', 'Swap position'); sw.onclick = () => { this.swapA = i; this.openP = null; this.buildCareer(); }; row.append(sw); if (c.squad.length > 7) { const back = Math.round(Career.price(p) * .4 / 10) * 10, rl = el('button', 'back', `Release, +${back}`); rl.onclick = () => { this.openP = null; save(Career.release(c, p.id)); }; row.append(rl); } w.append(row); return w;
  },
  foundClub(b) {
    let kit = this.newKit ?? 0; const lab = el('label', 'nameit'), inp = el('input'); inp.type = 'text'; inp.maxLength = 14; inp.value = this.newName ?? 'Harbour'; inp.oninput = () => { this.newName = inp.value; }; lab.append(el('span', '', 'Club name'), inp); const g = el('div', 'teams kits'); TEAMS.forEach((t, i) => { const q = paint(el('button'), t); q.setAttribute('aria-pressed', i === kit); q.setAttribute('aria-label', `${t.name} colours`); q.append(el('b', '', t.abbr)); q.onclick = () => { this.newKit = kit = i; for (const o of g.children) o.setAttribute('aria-pressed', o === q); }; g.append(q); });
    b.replaceChildren(el('p', 'lead', 'Start a club with nine unknowns. Play a seven-game league, train your players, sign better ones and try to win the title. Then do it again against stronger clubs.'), lab, el('h3', '', 'Colours'), g, sheetRow(['Found the club', () => { store.set('career', Career.create({ name: inp.value, kit })); this.newName = undefined; this.buildCareer(); $('career').scrollTop = 0; }]));
  },
  playCareer() { const c = store.get('career', null), f = Career.next(c); this.launch({ teams: f.teams, userTeam: 0, difficulty: f.difficulty, target: f.target, time: f.time, rain: f.time === 'rain', venue: f.venue, wind: this.windFor(f.wind, c.seed + c.week + c.season * 9), gust: .2 }, () => this.playCareer(), 'career'); },
  recordCareer(m) { const c = Career.record(store.get('career', null), m.score, m.spirit[0]); store.set('career', c); return c; },
};
const avg = s => Object.fromEntries([['trait', null], ...Career.SKILLS.map(([k]) => [k, s.reduce((a, p) => a + p[k], 0) / s.length])]);
const best = p => { const [k, n] = [...Career.SKILLS].sort((a, b) => p[b[0]] - p[a[0]])[0]; return `best at ${n.toLowerCase()}`; };
