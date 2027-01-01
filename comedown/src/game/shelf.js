// The long box: every issue he has made, kept in the browser. Pictures and pages are stored apart, so a cover can be shown without
// opening the whole issue. If the browser will not keep anything, they last until the page is closed.
const open = () => new Promise((ok, no) => { try { const r = indexedDB.open('comedown.comics', 1); r.onupgradeneeded = () => { r.result.createObjectStore('pic'); r.result.createObjectStore('issue'); }; r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); r.onblocked = () => no(new Error('blocked')); } catch (e) { no(e); } });
export class Shelf {
  constructor() { this.mem = { pic: new Map(), issue: new Map() }; this.db = null; this.ready = open().then(d => { this.db = d; }).catch(() => { this.lost = true; }); }
  async tx(st, mode, f) { await this.ready; if (!this.db) return undefined; return new Promise((ok, no) => { const t = this.db.transaction(st, mode), r = f(t.objectStore(st)); t.oncomplete = () => ok(r?.result); t.onerror = t.onabort = () => no(t.error); }); }
  put(id, blob) { this.mem.pic.set(id, blob); this.tx('pic', 'readwrite', s => s.put(blob, id)).catch(e => this.full(e)); if (this.mem.pic.size > 140) this.mem.pic.delete(this.mem.pic.keys().next().value); }
  async get(id) { if (!id) return null; return this.mem.pic.get(id) || await this.tx('pic', 'readonly', s => s.get(id)).catch(() => null) || null; }
  // No room left: the pictures go, oldest first, and the words stay.
  async full() { if (this.trimming) return; this.trimming = true; try { const K = await this.tx('pic', 'readonly', s => s.getAllKeys()) || []; for (const k of K.filter(k => !k.endsWith('/cover')).sort((a, b) => +a.split('/')[1] - +b.split('/')[1]).slice(0, 40)) await this.tx('pic', 'readwrite', s => s.delete(k)); this.trimmed = true; } catch { } this.trimming = false; }
  save(book, I) { const k = `${book}/${String(I.n).padStart(3, '0')}`; this.mem.issue.set(k, I); this.tx('issue', 'readwrite', s => s.put(JSON.parse(JSON.stringify(I)), k)).catch(() => { }); }
  async list(book) { const M = new Map(); const K = await this.tx('issue', 'readonly', s => s.getAllKeys()).catch(() => []) || []; const V = await this.tx('issue', 'readonly', s => s.getAll()).catch(() => []) || []; K.forEach((k, i) => M.set(k, V[i])); for (const [k, v] of this.mem.issue) M.set(k, v); return [...M].filter(([k]) => k.startsWith(book + '/')).sort((a, b) => a[0] < b[0] ? -1 : 1).map(x => x[1]); }
  async wipe(book) { for (const st of ['pic', 'issue']) { const K = await this.tx(st, 'readonly', s => s.getAllKeys()).catch(() => []) || []; for (const k of K) if (k.startsWith(book + '/')) await this.tx(st, 'readwrite', s => s.delete(k)).catch(() => { }); for (const k of [...this.mem[st].keys()]) if (k.startsWith(book + '/')) this.mem[st].delete(k); } }
}
