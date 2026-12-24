// Coat patterns, evaluated per vertex. Returns weights for palette colours B, C, D (A is the remainder),
// a darkening mask and a brightness multiplier, so one mesh serves every coat variant.
function coatWeights(kind, p, n, head, leg, len, H, hs, eye, er) {
  const f = k => fbm3(p[0] * k + 40, p[1] * k + 40, p[2] * k + 40), vn = (a, b, c, o = 0) => noise3(p[0] * a + 40 + o, p[1] * b + 40 + o, p[2] * c + 40 + o), fr = x => x - Math.floor(x);
  const ns = f(7), nn = ns - .5, up = n[1], q = [(p[0] - H.x) / hs, (p[1] - H.y) / hs, (p[2] - H.z) / hs], ax = Math.abs(p[0]), qa = Math.abs(q[0]); let w = [1, 0, 0, 0], sh = 1;
  const mix = (i, t) => { t = clamp(t); w = w.map((v, k) => v * (1 - t) + (k === i ? t : 0)); }, under = sstep(.05, -.65, up + nn * .7) * (1 - leg * .6), A = 0, B = 1, C = 2, D = 3;
  if (kind === 0) { mix(B, sstep(.4, .7, f(4)) * .5); mix(D, sstep(.15, .9, up + nn * .9) * (1 - leg) * (1 - head * .4) * .9); mix(C, Math.max(under, leg * .55)); mix(C, Math.max(head * sstep(.10, .2, q[2]) * sstep(.055, -.01, q[1] + nn * .03), head * sstep(0, -.06, q[1]))); mix(D, head * sstep(.17, .25, q[1]) * .9); mix(D, sstep(-.98, -1.1, p[2])); }
  else if (kind === 1) {
    mix(B, sstep(.2, 1, up) * .6); mix(C, Math.max(under, leg * sstep(.3, -.3, Math.abs(n[0]) - .6) * .5)); mix(C, head * Math.max(sstep(.02, -.04, q[1]), sstep(.035, 0, Math.hypot(qa - .075, q[1] - .125)) * (q[2] > .05 ? 1 : 0)));
    const b = Math.abs(fr(p[2] * 5.2 + nn * 1.5 + p[1] * .5) - .5) * 2, wd = lerp(.42, .2, sstep(.2, -.6, up)) + nn * .3, s1 = sstep(wd, wd - .12, b) * (1 - leg) * (1 - head), s2 = sstep(.36, .22, Math.abs(fr(p[1] * 9 + nn * 1.2) - .5) * 2 + nn * .4) * leg * (p[1] > .12 ? 1 : 0);
    const s3 = sstep(.4, .25, Math.abs(fr(Math.hypot(q[0] * .8, q[1] - .02) * 15 + nn * 1.1) - .5) * 2) * head * sstep(.16, .10, q[2]) * sstep(.06, .09, Math.hypot(q[0], q[1])), s4 = p[2] < -.8 ? sstep(.45, .3, Math.abs(fr(p[2] * 7) - .5) * 2) : 0; mix(D, Math.max(s1, s2, s3, s4)); mix(D, head * sstep(.175, .2, q[1]) * (q[2] < .02 ? 1 : 0)); }
  else if (kind === 2) { mix(B, sstep(.35, .75, ns) * sstep(-.2, .6, up)); mix(D, Math.max(leg * .7, sstep(.1, -.7, up) * .5)); mix(C, head * sstep(.13, .24, q[2]) * .9); }
  else if (kind === 3) { mix(C, Math.max(under, head * sstep(.02, -.05, q[1]) * sstep(.08, .18, q[2]))); const d = Math.hypot(p[0], (p[1] - H.y + .13) * .85, p[2] - H.z + .12), mane = sstep(.40, .33, d + nn * .05) * (1 - leg) * (1 - head * sstep(-.02, .06, q[2])), dk = sstep(.12, -.3, q[2] + q[1] * .5 + nn * .3); const keep = 1 - mane; w = [w[0] * keep, w[1] * keep + mane * (1 - dk), w[2] * keep, w[3] * keep + mane * dk]; mix(D, sstep(-1.4, -1.5, p[2])); }
  else if (kind === 4) { mix(D, sstep(.5, .75, f(3)) * .45); mix(C, sstep(-.1, 1, up) * .5); sh *= lerp(.72, 1, sstep(0, .16, Math.abs(vn(9, 16, 16) - .5) * 2)); mix(D, leg * sstep(.12, .03, p[1])); }
  else { mix(D, .4 * ns); mix(B, sstep(0, -.35, p[2]) * sstep(-.2, .5, up + nn * .5) * (1 - leg) * .85); const bare = sstep(.02, .008, len); mix(C, bare); sh *= lerp(1, .7 + .6 * ns, bare); sh *= 1 - .6 * head * sstep(.02, 0, Math.abs(q[1])) * (q[2] > .24 && ax < .04 && ax > .014 ? 1 : 0); }
  sh *= .88 + .24 * vn(22, 22, 22); const ed = Math.hypot(ax - eye.x, p[1] - eye.y, p[2] - eye.z);
  const dn = f(5) + .28 * leg + .2 * Math.max(-up, 0), sc = sstep(.05, 0, Math.abs(fr((p[2] * 2 + p[1] * 3) * 2.3) - .5)) * (vn(3, 4, 3, 17) > .6 ? 1 : 0);
  return { w, sh, dark: sstep(1.6, 1.1, ed / er) * head, dirt: dn, wound: sc };
}
