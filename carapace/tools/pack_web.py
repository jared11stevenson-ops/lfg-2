"""pack_web.py <dir with phone/ and desk/ exports> <out dir>: split and compress a browser build, and write its page."""
import hashlib, json, os, shutil, sys, zlib
src, out = sys.argv[1:3]; here = os.path.dirname(os.path.abspath(__file__)); PART = 12_000_000
shutil.rmtree(out, ignore_errors=True); os.makedirs(out)
def pack(path, name):
    raw = open(path, 'rb').read(); z = zlib.compress(raw, 9); parts = []; h = hashlib.sha256(z).hexdigest()[:8]   # new content, new name: a browser never mixes two versions
    for i in range(0, len(z), PART):
        f = f'{name}-{h}-{i // PART}.bin'; open(f'{out}/{f}', 'wb').write(z[i:i + PART]); parts.append({'f': f})
    return {'n': len(raw), 'z': len(z), 'parts': parts}
m = {'engine': pack(f'{src}/phone/index.wasm', 'engine'), 'phone': pack(f'{src}/phone/index.pck', 'phone'), 'desk': pack(f'{src}/desk/index.pck', 'desk')}
page = open(f'{here}/web/index.html').read(); a, b = page.index('/*MANIFEST*/'), page.index('/*END*/')
open(f'{out}/index.html', 'w').write(page[:a] + json.dumps(m) + page[b + 7:])
shutil.copy(f'{src}/phone/index.js', f'{out}/engine.js'); shutil.copy(f'{here}/web/cover.jpg', f'{out}/cover.jpg')
for w in ('audio.worklet', 'audio.position.worklet'): shutil.copy(f'{src}/phone/index.{w}.js', f'{out}/carapace.{w}.js')
print({k: round(v['z'] / 1e6, 1) for k, v in m.items()}, 'MB packed')
