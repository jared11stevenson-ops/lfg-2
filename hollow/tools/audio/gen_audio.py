#!/usr/bin/env python3
"""ASHWICK offline audio generator.

Synthesises every sound, ambience loop and music track from scratch (numpy only)
and encodes them to Ogg Vorbis in art/audio/{sfx,amb,music}/.

Usage:
  python3 tools/audio/gen_audio.py              # everything
  python3 tools/audio/gen_audio.py 'hit_*' mus_refuge   # name globs
  python3 tools/audio/gen_audio.py --list
  python3 tools/audio/gen_audio.py --kind sfx
"""
import fnmatch
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from common import REGISTRY, render  # noqa: E402
import sfx_defs  # noqa: E402,F401
import amb_defs  # noqa: E402,F401
import music_defs  # noqa: E402,F401
import siege_defs  # noqa: E402,F401  (v0.5 Night Siege)
import relic_defs  # noqa: E402,F401  (v0.6 Relics and Masteries)
import town_defs  # noqa: E402,F401  (v0.7 The Town Remembers)
import woods_defs  # noqa: E402,F401  (v0.8 Deeper Woods)
import kin_defs  # noqa: E402,F401  (v0.9 Kindred)
import finale_defs  # noqa: E402,F401  (v1.0 Roads That Return: title, dawn road, ending)


def main(argv):
    kind = None
    pats = []
    keep = False
    i = 0
    while i < len(argv):
        a = argv[i]
        if a == "--list":
            for k, m in REGISTRY.items():
                print("%-18s %-5s x%d%s" % (k, m["kind"], m["variants"], " loop" if m["loop"] else ""))
            return
        if a == "--kind":
            kind = argv[i + 1]
            i += 1
        elif a == "--wav":
            keep = True
        else:
            pats.append(a)
        i += 1
    names = [k for k, m in REGISTRY.items()
             if (not pats or any(fnmatch.fnmatch(k, p) for p in pats)) and (kind is None or m["kind"] == kind)]
    t_all = time.time()
    for k in names:
        m = REGISTRY[k]
        for v in range(1, m["variants"] + 1):
            t0 = time.time()
            path, x = render(k, v, keep)
            print("%-40s %6.2fs  %5.1f KB  (%.1fs)" % (os.path.relpath(path), x.shape[0] / 44100.0,
                                                       os.path.getsize(path) / 1024.0, time.time() - t0), flush=True)
    print("done %d sounds in %.1fs" % (len(names), time.time() - t_all))


if __name__ == "__main__":
    main(sys.argv[1:])
