"""Paired analysis of the additional Ad Hoc Networks revision experiments.

Requires NumPy and SciPy. Run after ``run_adhoc_jobs`` has finished. The
bootstrap resamples deployments (not individual rounds) with a fixed seed.
"""

from __future__ import annotations

import csv
from pathlib import Path

import numpy as np
from scipy.io import loadmat
from scipy.stats import wilcoxon


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "results" / "adhoc"
SEEDS = range(101, 111)
RNG = np.random.default_rng(20261003)
RESAMPLES = 20000


def sample(path: Path, field: str) -> float:
    return float(loadmat(path, simplify_cells=True)["S"][field])


def original(proto: str, n: int, seed: int, field: str) -> float:
    p = ROOT / "results" / "main" / f"main_N{n}_{proto.replace('-', '')}_s{seed}.mat"
    return sample(p, field)


def additional(scenario: str, proto: str, n: int, seed: int, field: str) -> float:
    p = OUT / f"{scenario}_N{n}_{proto.replace('-', '')}_s{seed}.mat"
    if field == "L80load" and scenario != "half-traffic":
        field = "L80"
    return sample(p, field)


def paired_stats(a: np.ndarray, b: np.ndarray) -> dict:
    diff = a - b
    idx = RNG.integers(0, len(a), size=(RESAMPLES, len(a)))
    mean_diff = diff[idx].mean(axis=1)
    ratio = a[idx].mean(axis=1) / b[idx].mean(axis=1) - 1
    lo, hi = np.quantile(mean_diff, [0.025, 0.975])
    rlo, rhi = np.quantile(ratio, [0.025, 0.975])
    p = wilcoxon(diff, alternative="two-sided", method="exact").pvalue
    return {
        "mean_proposed": np.mean(a), "mean_comparator": np.mean(b),
        "mean_difference": np.mean(diff), "ci_difference_low": lo,
        "ci_difference_high": hi, "gain_pct": 100 * (np.mean(a) / np.mean(b) - 1),
        "ci_gain_low_pct": 100 * rlo, "ci_gain_high_pct": 100 * rhi,
        "p_raw": p,
    }


def adjust_holm(rows: list[dict]) -> None:
    order = np.argsort([r["p_raw"] for r in rows])
    running = 0.0
    for rank, i in enumerate(order):
        running = max(running, (len(rows) - rank) * rows[i]["p_raw"])
        rows[i]["p_holm"] = min(1.0, running)


def write_csv(filename: str, rows: list[dict]) -> None:
    with (OUT / filename).open("w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


def main() -> None:
    main_rows = []
    for n in (50, 100, 200, 500):
        a = np.array([original("EER-AC", n, s, "delivered") for s in SEEDS])
        for proto in ("EER-RL", "EER-DRL", "EER-H"):
            source = original if proto != "EER-H" else lambda p, n, s, f: additional("heuristic", p, n, s, f)
            b = np.array([source(proto, n, s, "delivered") for s in SEEDS])
            main_rows.append({"N": n, "comparator": proto, **paired_stats(a, b)})
    adjust_holm(main_rows)
    write_csv("summary_main.csv", main_rows)

    stress_rows = []
    for scenario in ("edge-sink", "half-traffic", "range25"):
        a = np.array([additional(scenario, "EER-AC", 100, s, "delivered") for s in SEEDS])
        for proto in ("EER-RL", "EER-DRL", "EER-H"):
            b = np.array([additional(scenario, proto, 100, s, "delivered") for s in SEEDS])
            row = {"scenario": scenario, "comparator": proto, **paired_stats(a, b)}
            row["L80load_proposed"] = np.mean([additional(scenario,"EER-AC",100,s,"L80load") for s in SEEDS])
            row["L80load_comparator"] = np.mean([additional(scenario,proto,100,s,"L80load") for s in SEEDS])
            stress_rows.append(row)
    adjust_holm(stress_rows)
    write_csv("summary_stress.csv", stress_rows)

    ablation_rows = []
    for n in (100, 200):
        a = np.array([original("EER-AC", n, s, "delivered") for s in SEEDS])
        for label, old_tag, new_tag in (("greedy critic", "abl-criticonly", "abl200-greedy"),
                                         ("energy-aware CH score", "abl-scElection", "abl200-sc")):
            if n == 100:
                b = np.array([sample(ROOT / "results" / "ablation" / f"{old_tag}_N100_EERAC_s{s}.mat", "delivered") for s in SEEDS])
            else:
                b = np.array([additional(new_tag, "EER-AC", n, s, "delivered") for s in SEEDS])
            ablation_rows.append({"N": n, "comparator": label, **paired_stats(a, b)})
    adjust_holm(ablation_rows)
    write_csv("summary_ablation.csv", ablation_rows)

    signal_rows = []
    for variant in ("signal-actor", "signal-greedy"):
        row = {"variant": variant}
        for field in ("statusDecisions", "statusCandidates", "statusBytesActor", "statusBytesGreedy",
                      "statusEnergyActor", "statusEnergyGreedy", "Etotal", "delivered"):
            row[field] = np.mean([additional(variant, "EER-AC", 100, s, field) for s in SEEDS])
        row["candidates_per_decision"] = row["statusCandidates"] / row["statusDecisions"]
        signal_rows.append(row)
    write_csv("summary_signaling.csv", signal_rows)
    for filename in ("summary_main.csv", "summary_stress.csv", "summary_ablation.csv", "summary_signaling.csv"):
        print(f"\n{filename}")
        print((OUT / filename).read_text())


if __name__ == "__main__":
    main()
