// Bakes every creature and person to models/herd.bin: high-detail sculpt -> automatic retopology -> three LODs.
//   node tools/bake.mjs [ids,comma,separated] [--cells 220] [--cache dir]     (needs meshoptimizer; set MESHOPT to its folder)
import { Worker, isMainThread, workerData, parentPort } from 'worker_threads'; import { fileURLToPath, pathToFileURL } from 'url'; import fs from 'fs'; import os from 'os'; import path from 'path'; import zlib from 'zlib';
const here = path.dirname(fileURLToPath(import.meta.url)), root = path.join(here, '..'), arg = (k, d) => { const i = process.argv.indexOf('--' + k); return i > 0 ? process.argv[i + 1] : d; };
const { BODIES, FOLK, person } = await import(pathToFileURL(path.join(root, 'js/world/bodies.js'))); const { Sculpt } = await import(pathToFileURL(path.join(root, 'js/world/sdf.js')));
if (isMainThread) {
  const ids = [...Object.keys(BODIES), ...Object.keys(FOLK)], cache = arg('cache', path.join(os.tmpdir(), 'herd-cache')); fs.mkdirSync(cache, { recursive: true });
  const pick = process.argv[2] && !process.argv[2].startsWith('--') ? process.argv[2].split(',') : ids, todo = [...pick]; const opt = { cells: +arg('cells', 230), cache, lib: process.env.MESHOPT || path.join(root, 'node_modules/meshoptimizer') };
  await Promise.all(Array.from({ length: Math.min(4, os.cpus().length, todo.length) }, () => new Promise((ok, no) => { const w = new Worker(fileURLToPath(import.meta.url), { workerData: opt }); const next = () => w.postMessage(todo.shift() || null); w.on('message', m => { console.log(m); next(); }); w.on('error', no); w.on('exit', c => c ? no(new Error('worker ' + c)) : ok()); next(); })));
  const head = {}, parts = []; let off = 0; for (const id of ids) { const j = path.join(cache, id + '.json'); if (!fs.existsSync(j)) continue; const b = fs.readFileSync(path.join(cache, id + '.bin')); head[id] = { ...JSON.parse(fs.readFileSync(j)), off }; parts.push(b); off += b.length; }
  let h = Buffer.from(JSON.stringify(head)); h = Buffer.concat([h, Buffer.alloc((4 - h.length % 4) % 4, 32)]); const n = Buffer.alloc(4); n.writeUInt32LE(h.length); const raw = Buffer.concat([n, h, ...parts]), z = zlib.gzipSync(raw, { level: 9 }); fs.mkdirSync(path.join(root, 'models'), { recursive: true }); fs.writeFileSync(path.join(root, 'models/herd.bin'), z); console.log(Object.keys(head).length, 'models', (raw.length / 1e6).toFixed(2), 'MB raw', (z.length / 1e6).toFixed(2), 'MB gzip');
} else {
  const { MeshoptSimplifier: M } = await import(pathToFileURL(path.join(workerData.lib, 'meshopt_simplifier.js'))), { MeshoptEncoder: E } = await import(pathToFileURL(path.join(workerData.lib, 'meshopt_encoder.js'))); await M.ready; await E.ready; M.useExperimentalFeatures = true;
  const FINE = new Set(['giraffe', 'crocodile', 'serpent', 'crane', 'ostrich', 'camel', 'peacock']);
  const bake = id => {
    const t0 = Date.now(), folk = FOLK[id], s = folk ? person(folk) : BODIES[id].make(), o = s.raw(Math.round(workerData.cells * (FINE.has(id) ? 1.35 : folk ? 1.2 : 1)), true), n = o.p.length / 3, P = new Float32Array(o.p), q = 11, A = new Float32Array(n * q);
    for (let i = 0; i < n; i++) { for (let a = 0; a < 3; a++) { A[i * q + a] = o.n[i * 3 + a]; A[i * q + 3 + a] = Math.sqrt(Math.max(0, o.c[i * 3 + a])); } A[i * q + 6] = o.a[i * 4]; A[i * q + 7] = o.a[i * 4 + 1]; A[i * q + 8] = o.a[i * 4 + 2]; A[i * q + 9] = o.f[i * 2] * 20; A[i * q + 10] = o.f[i * 2 + 1]; }
    // the head is what players look at, so detail there costs the simplifier more to remove
    const W = [.45, .45, .45, .7, .7, .7, .05, .25, 1, .3, .2], simp = (I, tris, err, fl) => M.simplifyWithAttributes(I, P, 3, A, q, W, null, Math.min(I.length, Math.round(tris) * 3), err, fl)[0];
    const soft = new Uint32Array(o.i.slice(0, o.hs)), hard = new Uint32Array(o.i.slice(o.hs)), hv = hard.length / 3; const big = folk ? 11000 : hv > 9000 ? 6500 : 9000;
    const s0 = simp(soft, big, .02, []), cat = (a, b) => { const r = new Uint32Array(a.length + b.length); r.set(a); r.set(b, a.length); return r; };
    const h1 = hard.length ? simp(hard, Math.min(hv * .45, 1800), .05, ['Prune']) : hard, h2 = hard.length ? simp(h1, Math.min(hv * .14, 420), .2, ['Prune']) : hard, s1 = simp(s0, folk ? 2600 : 2300, .1, ['Prune']), s2 = simp(s1, 620, .35, ['Prune']);
    const L = [cat(s0, hard), cat(s1, h1), cat(s2, h2)], [map, cnt] = E.reorderMesh(L[0].slice(), true, true); const remap = I => I.map(v => map[v]);
    const inv = new Uint32Array(cnt); map.forEach((m, i) => { if (m !== 0xffffffff) inv[m] = i; }); const take = (src, k) => { const r = []; for (let i = 0; i < cnt; i++) for (let a = 0; a < k; a++) r.push(src[inv[i] * k + a]); return r; };
    const K = Sculpt.pack({ p: take(o.p, 3), n: take(o.n, 3), c: take(o.c, 3), a: take(o.a, 4), f: take(o.f, 2) }); const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9]; for (let i = 0; i < cnt; i++) for (let a = 0; a < 3; a++) { lo[a] = Math.min(lo[a], K.p[i * 3 + a]); hi[a] = Math.max(hi[a], K.p[i * 3 + a]); }
    const pos = new Uint16Array(cnt * 4); for (let i = 0; i < cnt; i++) for (let a = 0; a < 3; a++) pos[i * 4 + a] = Math.round((K.p[i * 3 + a] - lo[a]) / (hi[a] - lo[a]) * 65535);
    if (cnt > 65535) throw new Error(id + ' has too many vertices'); const idx = L.map((I, l) => { const r = remap(I); const c = E.reorderMesh(r.slice(), true, true)[0]; return Uint16Array.from(r); }); // shared vertices, one index list per LOD
    const pad = b => Buffer.concat([b, Buffer.alloc((4 - b.length % 4) % 4)]), B = x => pad(Buffer.from(x.buffer, x.byteOffset, x.byteLength)), buf = Buffer.concat([B(pos), B(K.n), B(K.c), B(K.a), B(K.f), ...idx.map(B)]);
    fs.writeFileSync(path.join(workerData.cache, id + '.bin'), buf); fs.writeFileSync(path.join(workerData.cache, id + '.json'), JSON.stringify({ n: cnt, lo: lo.map(v => +v.toFixed(5)), hi: hi.map(v => +v.toFixed(5)), idx: idx.map(i => i.length), piv: s.piv })); return `${id.padEnd(10)} ${soft.length / 3 | 0} -> ${idx.map(i => i.length / 3).join(' / ')} tris, ${cnt} verts, ${((Date.now() - t0) / 1000).toFixed(1)} s`;
  };
  parentPort.on('message', id => { if (!id) { process.exit(0); } parentPort.postMessage(bake(id)); });
}
