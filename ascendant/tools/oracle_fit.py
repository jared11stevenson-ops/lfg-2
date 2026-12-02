#!/usr/bin/env python3
"""Fit and score the Oracle. usage: oracle_fit.py fit_seeds... -- test_seeds...  (reads /tmp/oc_<seed>.txt)
Model: p_i ∝ g_i * (GATE_OUT if out else 1) * exp(-(eta_i - eta_min)/TAU). Metric: mean Brier per snapshot (lower better) vs uniform."""
import sys, math, itertools, collections
def load(seeds):
    snaps = collections.defaultdict(list)
    for s in seeds:
        try: lines = open(f"/tmp/oc_{s}.txt").read().splitlines()
        except FileNotFoundError: continue
        for ln in lines:
            if ln.startswith("ROW "):
                _, sd, tk, cid, eta, g, out, hit = ln.split()
                snaps[(sd, tk)].append((float(eta), float(g), int(out), int(hit)))
    return snaps
def probs(rows, tau, go):
    emin = min(r[0] for r in rows)
    w = [r[1] * (go if r[2] else 1.0) * math.exp(-(r[0] - emin) / tau) for r in rows]
    t = sum(w) or 1e-9
    return [x / t for x in w]
def brier(snaps, tau, go, uniform=False):
    tot = 0; n = 0
    for rows in snaps.values():
        if not any(r[3] for r in rows): continue
        p = [1 / len(rows)] * len(rows) if uniform else probs(rows, tau, go)
        tot += sum((pi - r[3]) ** 2 for pi, r in zip(p, rows)); n += 1
    return tot / max(n, 1), n
def top1(snaps, tau, go):
    ok = n = 0
    for rows in snaps.values():
        if not any(r[3] for r in rows): continue
        p = probs(rows, tau, go); ok += rows[max(range(len(rows)), key=lambda i: p[i])][3]; n += 1
    return ok, n
def calib(snaps, tau, go):
    bins = collections.defaultdict(lambda: [0, 0, 0.0])
    for rows in snaps.values():
        if not any(r[3] for r in rows): continue
        for pi, r in zip(probs(rows, tau, go), rows):
            b = min(int(pi * 5), 4); bins[b][0] += 1; bins[b][1] += r[3]; bins[b][2] += pi
    return {f"{b*20}-{b*20+20}%": (v[0], round(v[2] / v[0], 2), round(v[1] / v[0], 2)) for b, v in sorted(bins.items())}
if __name__ == "__main__":
    a = sys.argv[1:]; i = a.index("--"); fit = a[:i]; test = a[i + 1:]
    F = load(fit); T = load(test)
    best = min(itertools.product([40, 60, 90, 120, 180, 260, 400], [0.1, 0.2, 0.35, 0.5, 0.75, 1.0]), key=lambda x: brier(F, *x)[0])
    print("best tau, gate_out:", best, "fit brier %.4f (n=%d), uniform %.4f" % (*brier(F, *best), brier(F, 1, 1, True)[0]))
    print("TEST brier %.4f (n=%d), uniform %.4f, top-pick hits %s" % (*brier(T, *best), brier(T, 1, 1, True)[0], top1(T, *best)))
    print("TEST calibration (n, mean predicted, observed):", calib(T, *best))
    print("default (120, 0.35) on TEST: brier %.4f, top-pick %s" % (brier(T, 120, 0.35)[0], top1(T, 120, 0.35)))
