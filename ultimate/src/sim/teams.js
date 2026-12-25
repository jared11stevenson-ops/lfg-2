// Eight fictional clubs. Ratings are 0..1 and shape every player roll on the roster.
import { makeRng, clamp } from '../util.js';

export const TEAMS = [
  { id: 'tide', city: 'Port Merrow', name: 'Riptide', abbr: 'RIP', primary: '#0f7fb8', secondary: '#f4f7f5', accent: '#ffcf33', pattern: 1, speed: .72, throwing: .82, defense: .66, style: 'Patient handlers, break-side killers', ho: .3 },
  { id: 'kiln', city: 'Redbank', name: 'Kiln', abbr: 'KLN', primary: '#d8402a', secondary: '#2a1512', accent: '#f7b733', pattern: 2, speed: .78, throwing: .7, defense: .76, style: 'Relentless pressure and big bids', ho: .4 },
  { id: 'fern', city: 'Alder Pass', name: 'Understory', abbr: 'UND', primary: '#1f6b45', secondary: '#e9f2d8', accent: '#b8e04a', pattern: 3, speed: .7, throwing: .76, defense: .74, style: 'Small ball, never drops', ho: .7 },
  { id: 'volt', city: 'Marrow Bay', name: 'Live Wire', abbr: 'LVW', primary: '#f2c21b', secondary: '#1d1d22', accent: '#ffffff', pattern: 4, speed: .92, throwing: .62, defense: .64, style: 'Pure speed. Deep, then deeper', ho: .8 },
  { id: 'polar', city: 'Northline', name: 'Whiteout', abbr: 'WHT', primary: '#eef3f6', secondary: '#24476b', accent: '#e2483d', pattern: 1, speed: .7, throwing: .74, defense: .86, style: 'Suffocating marks, few mistakes', ho: .3 },
  { id: 'plum', city: 'Vesper', name: 'Nightjar', abbr: 'NJR', primary: '#5a2a78', secondary: '#f3d9ec', accent: '#ff8f5a', pattern: 5, speed: .8, throwing: .8, defense: .7, style: 'Hammers and highlight throws', ho: .5 },
  { id: 'clay', city: 'Mesa Verra', name: 'Dust Devils', abbr: 'DST', primary: '#e07a2c', secondary: '#fff1dc', accent: '#0f5c63', pattern: 3, speed: .84, throwing: .7, defense: .7, style: 'Wind-hardened cutters', ho: .6 },
  { id: 'onyx', city: 'Cardinal City', name: 'Monarchs', abbr: 'MON', primary: '#1b1c20', secondary: '#e9b949', accent: '#ffffff', pattern: 2, speed: .86, throwing: .86, defense: .84, style: 'Defending champions. No weak links', ho: .5 },
];

const FIRST = ['Ari', 'Juno', 'Mika', 'Tobi', 'Wren', 'Kai', 'Noor', 'Sol', 'Remy', 'Idris', 'Lux', 'Ona', 'Zeb', 'Cam', 'Bex', 'Dara', 'Eli', 'Fia', 'Gus', 'Hana', 'Ira', 'Jax', 'Kit', 'Lior', 'Mae', 'Nico', 'Oz', 'Pia', 'Quin', 'Ravi', 'Sana', 'Teo', 'Uma', 'Vik', 'Yara', 'Zuri'];
const LAST = ['Okafor', 'Lindqvist', 'Marsh', 'Tanaka', 'Reyes', 'Holloway', 'Adeyemi', 'Brandt', 'Castellan', 'Drummond', 'Eriksen', 'Fontaine', 'Gallo', 'Haddad', 'Ishikawa', 'Jovanic', 'Kowalczyk', 'Laurent', 'Mbeki', 'Navarro', 'Osei', 'Petrov', 'Quimby', 'Rosales', 'Sandoval', 'Thorne', 'Ueda', 'Varga', 'Whitlock', 'Xu', 'Yilmaz', 'Zamora', 'Beckett', 'Cruz', 'Dahl', 'Ferro'];
const SKIN = ['#f0c9a8', '#e3b08a', '#d19a70', '#b67a50', '#95603c', '#7a4d30', '#5f3d28'];
const HAIR = ['#1a1412', '#2b1c14', '#4a2f1d', '#7a4e2a', '#b98a4a', '#8c3b1f', '#d9c39a'];

/** Seven starters: 0-2 handlers, 3-6 cutters. Same team id always yields the same people. */
export function roster(team) {
  const ti = TEAMS.indexOf(team), r = makeRng(977 + ti * 131);
  const nums = new Set(), out = [];
  for (let i = 0; i < 7; i++) {
    let num; do num = 1 + ((r() * 98) | 0); while (nums.has(num)); nums.add(num);
    const handler = i < 3, star = i === 0 || i === 3;
    const v = (base, up) => clamp(base + r.range(-.12, .12) + up + (star ? .1 : 0), .3, 1);
    const fem = i % 2 === 1;
    out.push({
      name: FIRST[(ti * 7 + i * 5) % FIRST.length], last: LAST[(ti * 11 + i * 7 + 3) % LAST.length], num, star, handler, fem,
      speed: v(team.speed, handler ? -.06 : .05), throwing: v(team.throwing, handler ? .1 : -.12),
      catching: v(.75, handler ? 0 : .06), jump: v(.68, handler ? -.08 : .08), defense: v(team.defense, 0), stamina: v(.75, 0),
      look: { skin: SKIN[(r() * SKIN.length) | 0], hair: HAIR[(r() * (r.chance(.75) ? 4 : HAIR.length)) | 0], style: fem ? r.pick([3, 4, 5, 3]) : r.pick([0, 1, 2, 1, 6]), height: (fem ? .955 : 1.02) + r.range(-.035, .045) + (handler ? -.01 : .015), band: r.chance(.35), sleeve: r.chance(.22), glove: r.chance(.3) },
    });
  }
  return out;
}
export const teamRating = t => Math.round((t.speed + t.throwing + t.defense) / 3 * 100);
