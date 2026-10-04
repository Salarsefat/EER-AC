"""Summarize the independent-seed, frozen-parameter N=100 replication.

The seed set (201--210), protocols, and metrics were fixed before runs.
The unit of replication is the topology; all protocols share each topology.
"""

from __future__ import annotations

import csv
from pathlib import Path

import numpy as np
from scipy.io import loadmat
from scipy.stats import wilcoxon

ROOT = Path(__file__).resolve().parents[1]
RUNS = ROOT / "results" / "adhoc" / "replication"
SEEDS = tuple(range(201, 211))
PROTOCOLS = ("EER-RL", "EER-DRL", "EER-AC", "EER-H")
RNG = np.random.default_rng(20261003)


def values(protocol: str, field: str) -> np.ndarray:
    tag = protocol.replace("-", "")
    return np.array([
        float(loadmat(RUNS / f"replication_N100_{tag}_s{seed}.mat", simplify_cells=True)["S"][field])
        for seed in SEEDS
    ])


def main() -> None:
    data = {p: values(p, "delivered") for p in PROTOCOLS}
    a = data["EER-AC"]
    rows = []
    for protocol in PROTOCOLS:
        b = data[protocol]
        row = {
            "protocol": protocol,
            "delivered_mean": b.mean(),
            "delivered_sd": b.std(ddof=1),
            "L80_mean": values(protocol, "L80").mean(),
            "energy_per_reading_mean_mJ": values(protocol, "EperReading").mean(),
        }
        if protocol != "EER-AC":
            idx = RNG.integers(0, len(SEEDS), size=(20000, len(SEEDS)))
            ratios = 100 * (a[idx].mean(axis=1) / b[idx].mean(axis=1) - 1)
            row.update({
                "ac_gain_pct": 100 * (a.mean() / b.mean() - 1),
                "ac_gain_ci_low": np.quantile(ratios, 0.025),
                "ac_gain_ci_high": np.quantile(ratios, 0.975),
                "p_raw": wilcoxon(a - b, alternative="two-sided", method="exact").pvalue,
                "ac_favored_seeds": int(np.sum(a > b)),
            })
        rows.append(row)

    tested = sorted((r for r in rows if r["protocol"] != "EER-AC"), key=lambda r: r["p_raw"])
    running = 0.0
    for rank, row in enumerate(tested):
        running = max(running, (len(tested) - rank) * row["p_raw"])
        row["p_holm"] = min(1.0, running)

    fields = ("protocol", "delivered_mean", "delivered_sd", "L80_mean",
              "energy_per_reading_mean_mJ", "ac_gain_pct", "ac_gain_ci_low",
              "ac_gain_ci_high", "p_raw", "p_holm", "ac_favored_seeds")
    out = ROOT / "results" / "adhoc" / "summary_replication.csv"
    with out.open("w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=fields)
        writer.writeheader()
        writer.writerows(rows)
    print(out.read_text())


if __name__ == "__main__":
    main()
