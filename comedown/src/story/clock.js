// One hour in Bellwether is one year on Alter Earth. S.h counts Bellwether hours since the first night; floor(S.h) is the year over there.
// A month there costs five minutes here. An evening there costs about ten seconds.
export const year = S => Math.floor(S.h), DAYS = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
export const dayName = h => DAYS[Math.floor(h / 24) % 7], clock = h => { const m = Math.floor((h % 24) * 60 + .5), H = Math.floor(m / 60) % 24, n = m % 60; return `${H % 12 || 12}:${String(n).padStart(2, '0')} ${H < 12 ? 'a.m.' : 'p.m.'}`; };
const N = ['no', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen', 'eighteen', 'nineteen'], T = ['', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety'];
export const words = n => (n = Math.max(0, Math.floor(n))) < 20 ? N[n] : n < 100 ? T[n / 10 | 0] + (n % 10 ? '-' + N[n % 10] : '') : String(n); export const Words = n => { const w = words(n); return w[0].toUpperCase() + w.slice(1); };
export const years = n => `${words(n)} ${n === 1 ? 'year' : 'years'}`;
// The clock never runs backwards: a scene can only ask for its own hour or later.
// there: he is on Alter Earth, so the next time he arrives the gap is counted from here.
export function at(D, h, there) { const S = D.G.save; S.h = Math.max(S.h || 0, h); if (there) S.lastY = year(S); return year(S); }
// One hundred issues, one week. The book opens on a Sunday night and closes on the next: 168 hours here, 168 years there.
// The hour each of these issues begins. Everything between them is spaced evenly.
const MARKS = [[2, 11], [4, 14.6], [5, 20.4], [7, 23.4], [8, 25], [12, 32.2], [13, 33.8], [16, 38.3], [17, 39.6], [19, 42], [20, 47.2], [100, 166]];
export function due(n) { for (let i = 1; i < MARKS.length; i++) if (n <= MARKS[i][0]) { const [a, x] = MARKS[i - 1], [b, y] = MARKS[i]; return x + (y - x) * (n - a) / (b - a); } return 166 + (n - 100) * 1.4; }
// How many hours he has at home before this issue needs him. Two at least, until the week has slipped by six; going straight back wins some of it back.
export const hoursFor = S => Math.max(S.h - due(S.issue) < 6 ? 2 : 1, Math.min(3, Math.round(due(S.issue + 1) - S.h - .55)));
// How far along the city is: the Basin is built in six states.
export const stageOf = S => { const h = S.h; return h < 14 ? 1 : h < 22 ? 2 : h < 38 ? 3 : h < 42 ? 4 : 5; };
export const num = n => String(n).padStart(2, '0');
export const line = (S, there) => there ? `Year ${year(S)}  |  Bellwether ${clock(S.h)}` : `${dayName(S.h).slice(0, 3)} ${clock(S.h)}  |  Alter Earth: year ${year(S)}, day ${1 + Math.floor(S.h % 1 * 365)}`;
// How old somebody is over there, given their age on the first night. Baked faces are chosen from this.
export const AGE = { mara: 27, danny: 1, dov: 19, tamm: 6, widow: 14 };
export const age = (S, id) => AGE[id] + year(S);
export const aged = (S, id) => { const y = year(S); return id === 'mara' ? (y < 8 ? 'mara' : y < 30 ? 'mara2' : 'mara3') : id === 'danny' ? (y < 20 ? 'danny' : 'danny2') : id; };
