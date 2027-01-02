// Things people wrote down, and the bells. Nobody asks him to read any of it.
import { speak } from './sexton.js';
const dist2 = (a, b) => (a[0] - b[0]) ** 2 + (a[2] - b[2]) ** 2;
// key: [district, title, text, year it changes, what it says after]
export const WORDS = {
  marks: ['grates', 'Lines on a wall', 'Painted lines, going up, with years next to them. The highest one is over his head. Somebody has written NINE DAYS beside it, and under that, in different chalk, FELT LONGER.'],
  stair: ['grates', 'Third Stair Rules', '1. No wet nets on the banister. 2. If it rings three times, go UP. 3. If a man comes from the Assembly, you do not know which door is which. 4. No wet nets, Colin.', 60, '1. No nets. 2. If it rings three times, go UP. 3. If a man comes from the Assembly, offer him a seat and go and get everybody. 4. In memory of Colin, who never did learn.'],
  drawing: ['grates', 'A drawing, low down', 'It\'s him. He has five fingers on one hand and four on the other, and he\'s holding up a house. The house looks pleased about it. HE IS TALLER IN REAL LIFE, it says. He isn\'t.', 70, 'It\'s been framed. There\'s a card. ARTIST UNKNOWN, AGED ABOUT SIX. SHE SAYS SHE WOULD LIKE IT BACK.'],
  kettle: ['grates', 'The Low Kettle: prices', 'Tea, 1. Tea and a sit down, 2. Tea and somebody asks how you are, 3. Nobody ever orders the last one out loud. They just put down three.'],
  tram: ['grates', 'Lost, on the tram', 'Umbrellas, 41. A left boot. A trombone. One set of teeth (claimed). Would people PLEASE not take an umbrella that is not theirs.', 45, 'Umbrellas, 6. A right boot. Would whoever has the trombone PLEASE stop.'],
  fish: ['quay', 'At the Fish Steps', 'EEL. SMALL EEL. LONG EEL. THE OTHER FISH. There\'s no price on the last one. They haven\'t had the other fish in since before the wall. They like to keep the space.', 90, 'EEL. SMALL EEL. LONG EEL. THE OTHER FISH, 2 MARKS. Somebody has drawn six exclamation marks after it, and then somebody else has been embarrassed, and rubbed out five.'],
  tide: ['quay', 'The Tide Office window', 'WATER TODAY: DOWN. Under that there\'s a line for anything else you\'d like to report. He looks back through the book on the sill. It says DOWN on every page.'],
  boats: ['quay', 'Chalked on a net frame', 'FIRST BOAT: when Pol gets up. LAST BOAT: when Pol goes home. SUNDAYS: as above, but later.', 50, 'FIRST BOAT: seven. LAST BOAT: seven. We do miss Pol.'],
  gate: ['quay', 'The gate bell', 'It hasn\'t got a tongue. There\'s a plate. THE CLAPPER IS HELD AT THE ASSEMBLY FOR SAFE KEEPING, UNTIL THE WATER GOES DOWN.'],
  ship: ['slip', 'Float 12', 'LAUNCHING IN THE SPRING. The word SPRING has been painted over itself so often that it stands out from the board.', 80, 'LAUNCHING IN THE SPRING. There\'s a bunch of flowers tied to the post, and a card. It says: For Dad. Nearly.'],
  boots: ['slip', 'Canteen rules', 'Boots OFF. Yes, you. The soup is what it is. Anybody who hums goes outside. Anybody who sings can stop here as long as they like.'],
  days: ['slip', 'Days since anybody fell in', '3. Under it: NORRIS DOES NOT COUNT. Under that: Norris counts. N.', 40, '0. Under it: NORRIS, AGAIN. HE IS SEVENTY-ONE. SOMEBODY HAVE A WORD.'],
  pay: ['slip', 'Inside the plates', 'There are initials scratched on the side that goes inward, where nobody\'s ever going to see them. J.T. Then J.T.\'s girl. Then J.T.\'s girl\'s boy, who can\'t spell it.'],
  listen: ['antenna', 'The Listening Room', 'Take your hat off. Sit down. Do not talk until it has finished. If you hear your own name, tell the desk. It is nearly always a different one.'],
  ear: ['antenna', 'The Ear', 'Poured the year after the flood, to hear the sea coming forty minutes before it got here. On a quiet night it can hear somebody drop a spoon in the Grates. They have asked people to stop ringing up to say it was them.'],
  phone: ['antenna', 'Scratched in the box', 'If you ring this number a man called Edwin answers. He\'s very nice. Don\'t ask about his hip.', 55, 'If you ring this number it just rings. Ring it anyway. He\'d have liked that.'],
  news: ['antenna', 'Tone Four: tonight', 'Births: two. Lost: one glove. The water is where it was yesterday. Mrs. Pell would like it known that she is not the Mrs. Pell.', 75, 'Births: five. Found: one glove. The water is where it was yesterday. Mrs. Pell has asked us to say that she is sorry, and that she was.'],
  number: ['court', 'His place in the queue', 'The machine gives him a ticket. 80,114. There\'s a board on the wall, over the clerks. NOW SERVING: 312.', 50, 'He finds his ticket in the other pocket. 80,114. NOW SERVING: 313. Everybody in the queue looks quite excited.'],
  bench: ['court', 'A petition, for a bench', 'REFUSED. Petitioners may not be seated while petitioning for somewhere to sit.', 65, 'GRANTED. The bench is to be forty feet from the queue, so that nobody is tempted.'],
  fees: ['court', 'Scale of fees', 'To be heard, 4. To be heard today, 40. To be heard and believed, please ask at the side door.'],
  plinth: ['court', 'The four plinths', 'VELL, WHO KEPT THE WATER. PRYCE, WHO KEPT THE KEY. ONN, WHO KEPT THE BOOK. There isn\'t anybody on the fourth one. There\'s a plate, and it\'s been filed flat. Somebody leaves a candle on it.'],
  dog: ['court', 'Cut into the bone', 'It died here before there was a city, and nobody has ever found out what it was. Low down on the rib, about as high as a child can reach: THIS WAS A BIG DOG.'],
  press: ['orchard', 'Who is picking', 'TUESDAY: Hasp. Old Hasp. The Hasp that nobody is speaking to.', 55, 'TUESDAY: Hasp. Young Hasp. The Hasp that nobody is speaking to (different one).'],
  seeds: ['orchard', 'Painted on the drawers', 'SLEEPING CAPS, LEFT. WAKING CAPS, RIGHT. IF IN DOUBT, DO NOT.'],
  ada: ['orchard', 'A very tall one', 'We plant one each. This is Ada\'s. She said she didn\'t want any fuss, so we got her a small one.'],
  crow: ['orchard', 'The man in the field', 'It\'s wearing his coat. Somebody has taken real trouble over the chip in the mask. There\'s a sign round its neck. DOES NOT WORK ON THE BIRDS EITHER.'],
};
const LAND = { grates: 'The Grates', slip: 'Slipworks', antenna: 'Antenna Ward', court: 'Hollow Court', orchard: 'Night Orchard', quay: 'Barrier Quay' };
export const textOf = (k, y) => { const w = WORDS[k]; return w[3] && y >= w[3] ? w[4] : w[2]; };
const NOTE = [57, 55, 53, 52, 50], WHERE = ['the Grates', 'the Slipworks', 'the Antenna Ward', 'Hollow Court', 'the Orchard'];
// What the ledger says about it.
export function wordsPage(S, year, esc) { const R = S.read || {}, n = Object.keys(R).filter(k => WORDS[k]).length; if (!n) return ''; return `<h3>Written down</h3><p>${n} of ${Object.keys(WORDS).length} things that people put up for each other.</p>${Object.keys(LAND).map(d => { const L = Object.keys(WORDS).filter(k => WORDS[k][0] === d), H = L.filter(k => R[k] !== undefined); return H.length ? `<details class="wd"><summary>${LAND[d]} <span>${H.length} of ${L.length}</span></summary>${H.map(k => `<p><b>${esc(WORDS[k][1])}</b> ${esc(textOf(k, R[k]))}</p>`).join('')}</details>` : ''; }).join('')}`; }
export class Words {
  constructor(G, year) {
    this.G = G; this.year = year; this.run = []; this.t = 0; const W = G.world, S = G.save; S.read ||= {}; if (G.mode === 'practice') return;
    for (const [k, x, y, z] of W.read || []) G.use([x, y, z], WORDS[k][1], () => this.show(k, [x, y, z]), { r: 1.7, low: 1, words: k });
    for (const b of W.bells || []) G.use([b.p[0], 0, b.p[2]], b.mute ? 'The gate bell' : 'Ring it', () => b.mute ? this.show('gate', [b.p[0], 0, b.p[2]]) : this.ring(b), { r: 1.9, low: 1, words: 'bell' + b.k });
  }
  show(k, at) {
    const G = this.G, S = G.save, W = WORDS[k], was = S.read[k] !== undefined; let t = textOf(k, this.year); if (k === 'plinth' && S.flags.first) t += ' He runs his thumb over the plate. It\'s a W.'; S.read[k] = this.year; G.ui.paper(W[1], t); this.at = at; this.open = 1; G.audio?.click?.(at);
    if (!was) { const L = Object.keys(WORDS).filter(q => WORDS[q][0] === W[0]); if (L.every(q => S.read[q] !== undefined)) { S.ready[W[0]] = (S.ready[W[0]] || 0) + 1; G.ui.toast(`He has read everything that ${LAND[W[0]]} has to say. People there have noticed him reading it.`, 6); } }
  }
  ring(b) {
    const G = this.G, S = G.save; if (G.time < (this.nx || 0)) return; this.nx = G.time + .9; G.audio?.one?.('toll', NOTE[b.k], .8, 0, b.p); G.shake?.(.08); for (const a of G.life?.P || []) if (dist2(a.pos, b.p) < 400 && !a.ai?.fear) { a.lookAt = G.player; a.L.t = Math.min(a.L.t || 9, .6); }
    S.rang ||= 0; this.run.push(b.k); const n = this.run.length; if (b.k !== n - 1) { this.run = b.k === 0 ? [0] : []; if (b.k && !this.said) { this.said = 1; G.later(2, () => speak(G, `That is the bell for ${WHERE[b.k]}. It is not usually rung by itself. It sounds as though you have come in halfway.`, 6)); } else if (b.k === 0 && !S.rang) G.later(2, () => speak(G, 'That is the top one. There are four more, and each of them is a little lower. He used to do all five on the way home.', 7)); return; }
    if (n < 5) { G.later(1.6, () => speak(G, ['That is the top one. There are four more, and each of them is a little lower. He used to do all five on the way home.', 'Two. They are stopping in the street to listen. They do not know what they are waiting for.', 'Three. An old woman at the Kettle has put down her cup.', 'Four. There is one more. It is a long walk, and it is mostly trees.'][n - 1], 6)); return; }
    this.run = []; const first = !S.rang; S.rang++; G.later(2, () => { speak(G, first ? 'Five. He did that last, every night, so that they would know he had finished. ...It has been a good while since anybody in this city was told that it could go to bed.' : 'Five. Goodnight, everybody.', first ? 10 : 4); if (!first) return; for (const d of Object.keys(LAND)) S.ready[d] = (S.ready[d] || 0) + .5; G.dye?.('bone'); G.comic?.beat?.('place', { a: G.player }); }); for (const a of G.life?.P || []) if (!a.ai?.fear) a.L.cheer = 3;
  }
  tick() { const P = this.G.player; if (this.open && (!P || this.G.cine || dist2(P.pos, this.at) > 9)) { this.open = 0; this.G.ui.paper(); } }
}
