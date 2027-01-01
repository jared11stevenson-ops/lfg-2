// The score. One idea runs through all of it: a five-note fall, A G F E D. Come down.
// In Providence the horns land it. In Bellwether the guitar plays the same fall in the next key and stops one note short, the way the money does.
// It only lands at home in 'home', which plays at the very end.
// A part: i instrument, v loudness, g beats per step, at how heated things must be before it joins, sections by letter.
// Steps: a note (D4), notes together (D4+F4), '-' hold, '.' rest, '|' for the reader only. '*n' repeats the group in brackets before it.
const x = (s, n) => Array(n).fill(s).join(' ');
const ch = (L, g = 8) => L.split(' ').map(c => c + ' -'.repeat(g - 1)).join(' ');
export const SONGS = {
  // Patrol. Walking bass, pipes and skins; the street before anything has happened in it.
  basin: { bpm: 84, gain: 1, order: 'AABACB', parts: [
    { i: 'bass', v: 0.62, g: .5, A: 'D2 . . D2 | A1 . C2 . | D2 . . D2 | F2 . E2 . | A#1 . . A#1 | F2 . A#1 . | C2 . . C2 | G2 . E2 . | D2 . . D2 | A1 . C2 . | F2 . . F2 | C2 . F2 . | G2 . . G2 | D2 . G2 . | A2 . . A1 | C#2 . E2 .', B: 'G2 . . G2 | D2 . A#1 . | D2 . . D2 | A1 . D2 . | A#1 . . A#1 | F2 . D2 . | F2 . . C2 | F2 . E2 . | G2 . . G2 | D2 . G2 . | A#1 . . D2 | F2 . A#1 . | A1 . . A1 | E2 . A2 . | A2 . G2 . | E2 . C#2 .', C: 'D2 . . . | . . . A1 | D2 . . . | . . C2 . | D2 . . . | . . . A1 | D2 . . . | . . E2 . | F2 . . . | . . . C2 | G2 . . . | . . . D2 | A#1 . . . | . . . F2 | A1 . . . | C#2 . E2 .' },
    { i: 'strings', v: 0.42, g: 4, A: 'D3+A3+F4 D3+A3+E4 A#2+F3+D4 C3+G3+E4 D3+A3+F4 F3+C4+A4 G3+D4+A#4 A3+C#4+E4', B: 'G3+A#3+D4 D3+A3+F4 A#2+F3+D4 F3+A3+C4 G3+A#3+D4 A#2+F3+D4 A3+D4+E4 A3+C#4+E4', C: 'D3+A3 - - - F3+C4 G3+D4 A#2+F3 A2+E3' },
    { i: 'horn', v: 0.62, g: 1, B: '. . . . | A4 - - G4 | F4 - E4 - | C4 - - . | . . . . | A#4 - A4 G4 | A4 - - - | - - . .', C: 'A3 - - G3 | F3 - E3 - | D3 - - - | - - . . | A4 - - G4 | F4 - E4 - | D4 - - - | - - . .' },
    { i: 'piano', v: .28, g: .5, A: '. . . . . . . . | . . . D5 . . A4 . | . . . . . . . . | . . . C5 . . G4 . | . . . . . . . . | . . . F5 . . C5 . | . . . . D5 . . . | E5 . C#5 . A4 . . .' },
    { i: 'taiko', v: .5, g: .5, A: x('x . . . . . o .', 8), B: x('x . . o . . o .', 8), C: x('x . . . . . . .', 8) },
    { i: 'pipe', v: 0.26, g: .5, A: x('. . o . . . . x . . o . . x . .', 4), B: x('. . o . . . x . . . o . . o . x', 4), C: x('. . . . o . . . . . . . . . x .', 4) },
    { i: 'shake', v: 0.3, g: .25, A: x('. . x o', 32), B: x('o . x o', 32) },
    { i: 'snare', v: 0.42, g: .5, at: .35, A: x('. . . . x . . o', 8), B: x('. . . . x . o o', 8), C: x('. . . . x . . .', 8) },
    { i: 'stab', v: 0.5, g: .5, at: .5, A: x('D3 . D3 . . F3 . D3', 8), B: x('G3 . G3 . . D3 . G3', 8), C: x('D3 . D3 . . E3 . D3', 8) } ] },
  // Inside somebody else's building, not yet seen.
  sneak: { bpm: 92, gain: 1.25, order: 'AABA', parts: [
    { i: 'bass', v: .7, g: .5, A: 'D2 . . . . D2 . . | . . . . F2 . E2 . | D2 . . . . D2 . . | . . . . G#1 . A1 . | D2 . . . . D2 . . | . . . . F2 . G2 . | G#2 . . . . . G2 . | F2 . . . E2 . . .', B: 'A#1 . . . . A#1 . . | . . . . D2 . C#2 . | A#1 . . . . A#1 . . | . . . . E2 . D#2 . | G1 . . . . G1 . . | . . . . A#1 . A1 . | A1 . . . . . . . | C#2 . . . E2 . . .' },
    { i: 'rim', v: 0.42, g: .25, A: x('x . . . . . o . . . x . . . . .', 8), B: x('x . . . . . o . . . x . . o . .', 8) },
    { i: 'shake', v: 0.2, g: .25, A: x('. . x . . . x .', 16), B: x('. . x . . . x o', 16) },
    { i: 'strings', v: .22, g: 4, A: 'D4+A4 - D4+G#4 - D4+A4 - D4+G#4 C#4+G4', B: 'A#3+F4 - A#3+E4 - G3+D4 - A3+C#4 A3+E4' },
    { i: 'glass', v: .2, g: 1, A: '. . . . . . A5 . . . . . . G#5 . . . . . . . . . . . . . D6 . . . .', B: '. . . F5 . . . . . . . E5 . . . . . . . D5 . . . . . . C#5 . . . . .' },
    { i: 'stab', v: 0.5, g: .5, at: .35, A: x('D3 D3 . D3 . . D3 .', 8), B: x('A#2 A#2 . A#2 . . A#2 .', 8) },
    { i: 'taiko', v: .4, g: .5, at: .35, A: x('x . . o . . x .', 8), B: x('x . . o . . x .', 8) } ] },
  // A fight. The ostinato never stops; the rest arrives as it gets worse.
  fight: { bpm: 138, gain: 1, order: 'ABAC', parts: [
    { i: 'stab', v: 0.8, g: .5, A: [x('D3 D3 F3 D3 A3 D3 G3 F3', 2), x('D3 D3 F3 D3 A3 D3 A#3 A3', 2), x('A#2 A#2 D3 A#2 F3 A#2 D3 A#2', 2), x('C3 C3 E3 C3 G3 C3 E3 G3', 2)].join(' '), B: [x('G2 G2 A#2 G2 D3 G2 A#2 D3', 2), x('D3 D3 F3 D3 A3 D3 F3 A3', 2), x('A#2 A#2 D3 A#2 F3 A#2 D3 F3', 2), x('A2 A2 C#3 A2 E3 A2 C#3 E3', 2)].join(' '), C: [x('D3 D3 D3 . D3 D3 F3 .', 2), x('D#3 D#3 D#3 . D#3 D#3 G3 .', 2), x('D3 D3 D3 . D3 D3 A3 .', 2), 'C#3 C#3 E3 C#3 G3 C#3 E3 G3', 'A3 . A3 . A3 G3 F3 E3'].join(' ') },
    { i: 'bass', v: 0.5, g: .5, A: [x('D2 . D2 D2 . D2 . C2', 4), x('A#1 . A#1 A#1 . A#1 . F2', 2), x('C2 . C2 C2 . C2 . G2', 2)].join(' '), B: [x('G1 . G1 G1 . G1 . D2', 2), x('D2 . D2 D2 . D2 . A1', 2), x('A#1 . A#1 A#1 . A#1 . F2', 2), x('A1 . A1 A1 . A1 . E2', 2)].join(' '), C: [x('D2 . . . D2 . . .', 2), x('D#2 . . . D#2 . . .', 2), x('D2 . . . D2 . . .', 2), x('A1 . A1 A1 . A1 A1 A1', 2)].join(' ') },
    { i: 'taiko', v: 0.5, g: .5, A: x('x . . x . . x . x . . x . x o o', 4), B: x('x . o x . . x . x . o x . x x o', 4), C: x('x . . . x . . . x . . . x . x x', 4) },
    { i: 'frame', v: 0.42, g: .25, A: x('. . x . . o x . . . x . o . x o', 8), B: x('. . x . . o x . . o x . o . x o', 8), C: x('. . x . . . x . . . x . . . x x', 8) },
    { i: 'snare', v: 0.62, g: .5, at: .3, A: x('. . x . . . x .', 8), B: x('. . x . . . x o', 8), C: x('. . x . . . x .', 8) },
    { i: 'pipe', v: 0.34, g: .5, at: .3, A: x('. x . . . x . o . . x . . x . .', 4), B: x('. x . . o x . . . x . . x . o .', 4) },
    { i: 'horn', v: 1.0, g: .5, at: .45, A: '. . . . . . . . | A3 - - - G3 - - - | F3 - E3 - D3 - - - | - - . . . . . . | . . . . . . . . | D4 - - - C4 - - - | E4 - D4 - C4 - - - | - - . . . . . .', B: 'D4 - - . A#3 - - . | G3 - - - - - . . | A3 - - . F3 - - . | D3 - - - - - . . | A4 - - - G4 - - - | F4 - - - E4 - - - | C#4 - - - E4 - - - | A4 - - - - - - -', C: 'D4 - - - - - - - | A3 - - - - - - - | D#4 - - - - - - - | A#3 - - - - - - - | A4 - - - G4 - - - | F4 - - - E4 - - - | C#4 - - - - - - - | - - - - . . . .' },
    { i: 'strings', v: 0.7, g: 4, at: .6, A: 'D4+A4 D4+A4 F4+D5 F4+C5 D4+A#4 D4+A#4 E4+C5 G4+C5', B: 'D4+A#4 D4+G4 F4+A4 D4+A4 F4+A#4 D4+A#4 E4+A4 C#4+A4', C: 'D4+A4 F4+A4 D#4+A#4 G4+A#4 D4+A4 F4+D5 E4+C#5 G4+C#5' },
    { i: 'choir', v: 0.8, g: 4, at: .8, A: 'D4 - F4 - D4 - E4 -', B: 'D4+G4 - D4+F4 - D4+A#4 - E4+A4 -', C: 'D4+A4 - D#4+A#4 - F4+A4 - E4+C#5 -' } ] },
  // Somebody with a name. Slower, heavier, in threes, with the floor a semitone away.
  boss: { bpm: 108, gain: 1, order: 'AABAC', parts: [
    { i: 'boom', v: 0.36, g: 1, A: x('x . . . x . x . x . . . x . . .', 2), B: x('x . . . x . . .', 4), C: x('x . x . x . x .', 4) },
    { i: 'taiko', v: 0.46, g: 1 / 3, A: x('x . . x . o x . . x o o', 8), B: x('x . . . . o x . . . . o', 8), C: x('x . o x . o x . o x x x', 8) },
    { i: 'anvil', v: 0.34, g: 1, A: x('. . x . . . x .', 4), B: x('. . . . . . x .', 4), C: x('. x . x . x . x', 4) },
    { i: 'stab', v: 0.85, g: 1 / 3, A: [x('D2 . D2 D2 . D2 F2 . D2 D#2 . D2', 4), x('D2 . D2 D2 . D2 G#2 . G2 D#2 . D2', 4)].join(' ').replace(/([A-G]#?)2/g, '$13'), B: x('D3 . . . . . D#3 . . . . .', 8), C: [x('D3 D3 D3 F3 F3 F3 G#3 G#3 G#3 A3 A3 A3', 4), x('D#3 D#3 D#3 G3 G3 G3 A#3 A#3 A#3 A3 G3 D#3', 4)].join(' ') },
    { i: 'bass', v: 0.5, g: 1, A: x('D2 . D2 D#2', 8), B: x('D2 - - D#2', 8), C: [x('D2 . D2 F2', 4), x('D#2 . D#2 G2', 4)].join(' ') },
    { i: 'horn', v: 1.05, g: 1, at: .2, A: '. . . . | D4 - D#4 - | D4 - - - | . . . . | . . . . | A4 - G#4 - | G4 - D#4 - | D4 - - -', B: 'A4 - - G4 | F4 - D#4 - | D4 - - - | - - . . | D4 - - C4 | A#3 - A3 - | D3 - - - | - - . .', C: 'D4+A4 - - - | F4+A4 - - - | D4+G#4 - - - | D4+A4 - - - | D#4+A#4 - - - | G4+A#4 - - - | D#4+A4 - - - | D4+G#4 - - -' },
    { i: 'choir', v: 0.72, g: 4, A: 'D3+A3 D3+A3 D3+A#3 D3+A3 D3+A3 D3+A3 D#3+A#3 D3+A3', B: 'D4+F4 D4+G4 D4+F4 D4+A4 D4+F4 A#3+D4 D#4+G4 D4+F4', C: 'D4+A4 F4+A4 D4+G#4 D4+A4 D#4+A#4 G4+A#4 D#4+A4 D4+G#4' },
    { i: 'strings', v: 0.75, g: 1, at: .5, A: x('D5 - D#5 - D5 - C#5 -', 4), B: x('F4+A4 - - -', 8), C: x('A4 - A#4 - A4 - G#4 -', 4) },
    { i: 'snare', v: 0.55, g: 1 / 3, at: .6, A: x('. . . x . . . . . x . o', 8), C: x('. . o x . o . . o x o o', 8) } ] },
  // Bellwether. A guitar he sold, a piano nobody tuned. C A# A G, and then nothing.
  bell: { bpm: 72, gain: 1.45, order: 'ABAC', parts: [
    { i: 'guitar', v: .62, g: .5, A: 'F2 . C3 . A3 . C3 . | . . F3 . C4 . A3 . | C3 . G3 . E4 . C4 . | . . G3 . C4 . . . | A#2 . F3 . D4 . A#3 . | . . F3 . D4 . C4 . | A#2 . F3 . D4 . . . | C3 . G3 . . . . .', B: 'D3 . A3 . F4 . D4 . | . . A3 . D4 . . . | A#2 . F3 . D4 . A#3 . | . . F3 . A#3 . . . | F2 . C3 . A3 . F3 . | . . C3 . A3 . . . | C3 . G3 . C4 . E4 . | G4 . . . . . . .', C: 'F2 . C3 . A3 . . . | . . . . . . . . | C3 . G3 . E4 . . . | . . . . . . . . | A#2 . F3 . D4 . . . | . . . . . . . . | C3 . . . . . . . | . . . . . . . .' },
    { i: 'piano', v: .46, g: 1, A: '. . . . | C5 - - A#4 | A4 - G4 - | - - - - | . . . . | D5 - - C5 | A#4 - G4 - | - - - -', B: 'A4 - - F4 | D4 - - - | . . . . | F4 - A4 A#4 | C5 - - - | - - A4 - | G4 - - - | - - - -', C: 'C5 - - - | A#4 - - - | A4 - - - | G4 - - - | - - - - | . . . . | . . . . | . . . .' },
    { i: 'cello', v: .3, g: 4, B: 'D3 - A#2 - A2 - C3 -', C: '. . . . D3 - C3 -' } ] },
  // Bad news, late.
  sad: { bpm: 58, gain: 1.8, order: 'ABAC', parts: [
    { i: 'piano', v: .52, g: .5, A: 'D3 A3 D4 . F4 . . . | . . . . E4 . . . | A#2 F3 A#3 . D4 . . . | . . . . C4 . . . | G2 D3 A#3 . D4 . . . | . . . . A#3 . . . | A2 E3 A3 . C#4 . . . | . . . . E4 . . .', B: 'F2 C3 A3 . C4 . . . | . . . . A3 . . . | C3 G3 C4 . E4 . . . | . . . . G4 . . . | A#2 F3 D4 . F4 . . . | . . . . D4 . . . | A2 E3 A3 . D4 . . . | . . . . C#4 . . .', C: 'D3 A3 D4 . . . . . | . . . . . . . . | A#2 F3 D4 . . . . . | . . . . . . . . | G2 D3 A#3 . . . . . | A2 E3 C#4 . . . . . | D3 . . . . . . . | . . . . . . . .' },
    { i: 'cello', v: .58, g: 1, B: 'A3 - - G3 | F3 - E3 - | C3 - - - | - - E3 - | D4 - - C4 | A#3 - A3 - | A3 - - - | G3 - E3 -', C: 'A3 - - - | G3 - - - | F3 - - - | E3 - - - | D3 - - - | C#3 - E3 - | D3 - - - | - - - -' },
    { i: 'strings', v: .22, g: 4, B: 'F3+C4 - E3+C4 - F3+D4 - E3+A3 -', C: 'D3+A3 - F3+A#3 - D3+G3 E3+A3 D3+A3 -' } ] },
  // The Saint Wall, and every room where a name is read out.
  wall: { bpm: 54, gain: 0.9, order: 'ABC', parts: [
    { i: 'choir', v: .62, g: 2, A: 'D4+A4 - D4+G4 - C4+F4 - C4+E4 - A#3+D4 - A#3+F4 - A3+E4 - A3+C#4 -', B: 'F4+A4 - E4+G4 - D4+F4 - C4+E4 - A#3+D4 - G3+D4 - A3+D4 - A3+C#4 -', C: 'D4+A4 - - - D4+G4 - - - D4+F4 - - - D4 - - -' },
    { i: 'strings', v: .3, g: 4, A: 'D3+A3 A#2+G3 F2+C3 C3+G3 A#2+F3 G2+D3 A2+E3 A2+E3', B: 'D3+A3 C3+G3 A#2+F3 C3+G3 G2+D3 A#2+D3 A2+E3 A2+E3', C: 'D3+A3 - A#2+G3 - A#2+F3 - D3+A3 -' },
    { i: 'toll', v: .4, g: 4, A: 'D3 . . . D3 . . .', B: 'D3 . . . D3 . . .', C: 'D3 . . . D3 . . .' },
    { i: 'cello', v: .42, g: 1, B: 'A3 - - G3 | F3 - E3 - | D3 - - - | - - . . | F3 - - E3 | D3 - C3 - | A2 - - - | - - - -' } ] },
  // The cover. Guitar alone, then the horns answer from the other side of the glass.
  title: { bpm: 69, gain: 1.3, order: 'ABCA', parts: [
    { i: 'guitar', v: .66, g: .5, A: 'D3 . A3 . D4 . F4 . | . . A3 . E4 . D4 . | A#2 . F3 . D4 . F4 . | . . F3 . E4 . D4 . | F2 . C3 . A3 . C4 . | . . C3 . A3 . . . | C3 . G3 . C4 . E4 . | . . G3 . D4 . C4 .', B: 'D3 . A3 . D4 . F4 . | . . A3 . E4 . D4 . | A#2 . F3 . D4 . F4 . | . . F3 . E4 . D4 . | G2 . D3 . A#3 . D4 . | . . D3 . A#3 . . . | A2 . E3 . A3 . C#4 . | . . E3 . A3 . . .', C: 'D3 . A3 . D4 . F4 . | . . . . . . . . | A#2 . F3 . D4 . . . | . . . . . . . . | G2 . D3 . A#3 . D4 . | A2 . E3 . C#4 . . . | D3 . A3 . D4 . . . | . . . . . . . .' },
    { i: 'piano', v: .4, g: 1, A: '. . . . | A4 - - G4 | F4 - E4 - | - - - - | . . . . | C5 - - A4 | G4 - - - | - - - -' },
    { i: 'horn', v: .44, g: 1, B: 'A3 - - G3 | F3 - E3 - | D3 - - - | - - . . | A#3 - - A3 | G3 - D3 - | E3 - - - | - - . .', C: 'A4 - - G4 | F4 - E4 - | D4 - - - | - - . . | A#4 - - A4 | G4 - E4 - | D4 - - - | - - - .' },
    { i: 'strings', v: .32, g: 4, B: 'D3+A3+F4 - A#2+F3+D4 - G3+A#3+D4 - A2+E3+C#4 -', C: 'D3+A3+F4 - A#2+F3+D4 - G3+D4+A#4 A3+C#4+E4 D3+A3+F4 -' },
    { i: 'boom', v: .5, g: 4, C: 'x . x . x x x .' }, { i: 'taiko', v: .3, g: .5, C: x('x . . . . . o .', 8) }, { i: 'choir', v: .3, g: 4, C: 'D4+A4 - D4+F4 - D4+A#4 C#4+E4 D4+A4 -' } ] },
  // The last page. The guitar gets its fifth note.
  home: { bpm: 66, gain: 1.25, order: 'AB', parts: [
    { i: 'guitar', v: .6, g: .5, A: 'F2 . C3 . A3 . C4 . | . . F3 . C4 . A3 . | C3 . G3 . E4 . C4 . | . . G3 . C4 . . . | A#2 . F3 . D4 . A#3 . | . . F3 . D4 . . . | C3 . G3 . E4 . . . | F2 . C3 . A3 . . .', B: 'D3 . A3 . F4 . D4 . | . . A3 . D4 . . . | A#2 . F3 . D4 . . . | C3 . G3 . E4 . . . | F2 . C3 . A3 . C4 . | F4 . . . . . . . | . . . . . . . . | . . . . . . . .' },
    { i: 'piano', v: .46, g: 1, A: '. . . . | C5 - - A#4 | A4 - G4 - | - - - - | . . . . | D5 - - C5 | A#4 - G4 - | F4 - - -', B: 'A4 - - F4 | D4 - - - | C5 - A#4 - | A4 - G4 - | F4 - - - | - - - - | . . . . | . . . .' },
    { i: 'strings', v: .28, g: 4, A: '. . E3+C4 - F3+D4 - E3+C4 F3+C4', B: 'F3+D4 - F3+D4 E3+C4 F3+C4+A4 - - -' }, { i: 'cello', v: .3, g: 4, B: 'D3 - A#2 C3 F2 - - -' } ] },
};
// Short answers to what just happened.
export const STINGS = {
  win: { bpm: 138, parts: [{ i: 'taiko', v: .8, g: .5, s: 'x . x . X . . .' }, { i: 'horn', v: .6, g: .5, s: 'F3+A3 - E3+G3 - D3+A3+D4 - - - - - - .' }, { i: 'strings', v: .4, g: 1, s: 'F4+A4 E4+G4 D4+A4 - - -' }] },
  lose: { bpm: 60, parts: [{ i: 'boom', v: .8, g: 1, s: 'x . . .' }, { i: 'cello', v: .6, g: .5, s: 'F3 - E3 - D#3 - - - - -' }, { i: 'strings', v: .3, g: 1, s: 'D3+G#3 - - - -' }] },
  page: { bpm: 84, parts: [{ i: 'boom', v: .6, g: 1, s: 'x . . . .' }, { i: 'horn', v: .5, g: .5, s: 'A3 - - G3 F3 - E3 - D3 - - - - - -' }, { i: 'strings', v: .36, g: 2, s: 'D3+A3 A#2+F3 D3+A3 - -' }] },
  find: { bpm: 120, parts: [{ i: 'glass', v: .5, g: .25, s: 'D5 F5 A5 D6 - - - -' }, { i: 'piano', v: .3, g: .25, s: 'D4 F4 A4 D5' }] },
};
const PC = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 }; export const midi = n => 12 * (+n.at(-1) + 1) + PC[n[0]] + (n[1] === '#' ? 1 : 0);
// A line of steps into [beat, length, pitch or null, loudness].
export function read(s, g) { const L = [], T = s.split(/\s+/).filter(t => t && t !== '|'); let held = []; T.forEach((t, i) => { if (t === '-') { for (const e of held) e[1] += g; return; } held = []; if (t === '.') return; if (/^[xXo]$/.test(t)) { L.push([i * g, g, null, t === 'X' ? 1.25 : t === 'x' ? 1 : .5]); return; } for (const n of t.split('+')) { if (!/^[A-G]#?\d$/.test(n)) throw new Error('bad note ' + t); const e = [i * g, g, midi(n), 1]; L.push(e); held.push(e); } }); L.beats = T.length * g; return L; }
export const compile = S => { const o = {}; for (const k of new Set(S.order)) { const E = []; let b = 0; S.parts.forEach((p, i) => { if (p[k]) { const L = read(p[k], p.g); b = Math.max(b, L.beats); for (const e of L) E.push([...e, i]); } }); E.sort((a, c) => a[0] - c[0]); E.beats = b; o[k] = E; } return o; };
