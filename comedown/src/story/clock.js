// One hour in Bellwether is one year on Alter Earth. S.h counts Bellwether hours since the first night; floor(S.h) is the year over there.
// A month there costs five minutes here. An evening there costs about ten seconds.
export const year = S => Math.floor(S.h), DAYS = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
export const dayName = h => DAYS[Math.floor(h / 24) % 7], clock = h => { const m = Math.floor((h % 24) * 60 + .5), H = Math.floor(m / 60) % 24, n = m % 60; return `${H % 12 || 12}:${String(n).padStart(2, '0')} ${H < 12 ? 'a.m.' : 'p.m.'}`; };
const N = ['no', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen', 'eighteen', 'nineteen'], T = ['', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety'];
export const words = n => n < 20 ? N[n] : n < 100 ? T[n / 10 | 0] + (n % 10 ? '-' + N[n % 10] : '') : String(n); export const Words = n => { const w = words(n); return w[0].toUpperCase() + w.slice(1); };
export const years = n => `${words(n)} ${n === 1 ? 'year' : 'years'}`;
// The clock never runs backwards: a scene can only ask for its own hour or later.
// there: he is on Alter Earth, so the next time he arrives the gap is counted from here.
export function at(D, h, there) { const S = D.G.save; S.h = Math.max(S.h || 0, h); if (there) S.lastY = year(S); return year(S); }
// Hour at which each stretch at home begins, and how many hours he has before he is needed somewhere.
export const HOME = { 2: [11, 3], 3: [20.2, 3], 4: [29, 3], 5: [33, 3], 6: [39.5, 2] };
export const line = (S, there) => there ? `Year ${year(S)}  |  Bellwether ${clock(S.h)}` : `${dayName(S.h).slice(0, 3)} ${clock(S.h)}  |  Alter Earth: year ${year(S)}, day ${1 + Math.floor(S.h % 1 * 365)}`;
// How old somebody is over there, given their age on the first night. Baked faces are chosen from this.
export const AGE = { mara: 27, danny: 1, dov: 19, tamm: 6, widow: 14 };
export const age = (S, id) => AGE[id] + year(S);
export const aged = (S, id) => { const y = year(S); return id === 'mara' ? (y < 8 ? 'mara' : y < 30 ? 'mara2' : 'mara3') : id === 'danny' ? (y < 20 ? 'danny' : 'danny2') : id; };
