"""Analyze paired battery-charged status runs without changing saved data."""
from pathlib import Path
import csv
import numpy as np
from scipy.io import loadmat
from scipy.stats import wilcoxon

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "results/adhoc/control_charged"
SEEDS = list(range(101, 111)) + list(range(201, 211))
PROFILES = ("EERAC_fresh", "EERH_fresh", "EERH_periodic")
METRICS = ("delivered", "L80", "EperReading", "chargedControlJ",
           "chargedStatusBytes", "chargedStatusMessages")


def load(profile, seed, n):
    d = loadmat(DATA / f"{profile}_N{n}_s{seed}.mat", simplify_cells=True)
    assert d["job"]["energyError"] < 1e-8
    return d["S"]


def paired_comparison(a, h, rng):
    diff = a - h
    gain = 100 * (a.mean() / h.mean() - 1)
    indices = rng.integers(0, len(a), size=(100000, len(a)))
    boot = 100 * (a[indices].mean(axis=1) / h[indices].mean(axis=1) - 1)
    ci = np.quantile(boot, [.025, .975])
    p = wilcoxon(diff, alternative="two-sided", method="exact").pvalue
    return gain, ci, p, int((diff > 0).sum())


def report(n, seeds, name, rng):
    rows = []
    for seed in seeds:
        for profile in PROFILES:
            s = load(profile, seed, n)
            rows.append({"N": n, "seed": seed, "profile": profile,
                         **{k: s[k] for k in METRICS}})
    by = {(r["profile"], r["seed"]): r for r in rows}
    print(f"\n{name} N={n} n={len(seeds)}")
    for profile in PROFILES:
        print(profile, " ".join(f"{k}={np.mean([by[profile,s][k] for s in seeds]):.4f}"
                                for k in METRICS))
    a = np.array([by["EERAC_fresh", s]["delivered"] for s in seeds])
    ps = []
    for profile in PROFILES[1:]:
        h = np.array([by[profile, s]["delivered"] for s in seeds])
        gain, ci, p, wins = paired_comparison(a, h, rng)
        ps.append(p)
        print(f"AC vs {profile}: gain={gain:.3f}% CI=[{ci[0]:.3f},{ci[1]:.3f}] p={p:.6g} wins={wins}/{len(seeds)}")
    if name in ("original", "replication"):
        if ps[0] <= ps[1]:
            padj = [min(1, 2 * ps[0]), max(ps)]
        else:
            padj = [max(ps), min(1, 2 * ps[1])]
        print(f"Within-subset exploratory Holm p: fresh={padj[0]:.6g}, "
              f"periodic={padj[1]:.6g}")
    return rows, ps


def main():
    rng = np.random.default_rng(20261003)
    report(100, SEEDS[:10], "original", rng)
    report(100, SEEDS[10:], "replication", rng)
    rows, p100 = report(100, SEEDS, "pooled", rng)
    if all((DATA / f"{profile}_N200_s{seed}.mat").exists()
           for seed in range(101, 111) for profile in PROFILES):
        rows200, p200 = report(200, list(range(101, 111)), "denser", rng)
        rows += rows200
        p = np.array(p100 + p200)
        order = np.argsort(p)
        holm = np.empty(4)
        running = 0.0
        for rank, idx in enumerate(order):
            running = max(running, min(1, (4-rank)*p[idx]))
            holm[idx] = running
        print("Holm four-comparison adjusted p: "
              f"N100 fresh={holm[0]:.6g}, N100 periodic={holm[1]:.6g}, "
              f"N200 fresh={holm[2]:.6g}, N200 periodic={holm[3]:.6g}")
    with (DATA / "paired_results.csv").open("w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["N", "seed", "profile", *METRICS])
        w.writeheader()
        w.writerows(rows)


if __name__ == "__main__":
    main()
