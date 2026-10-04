"""Recompute service lifetime from saved per-round deliveries at N=100.

This is a post hoc metric-definition check, not a new protocol experiment.
Original traces are used for EER-RL, EER-DRL, and EER-AC; matched EER-H
reruns supply the traces omitted from its summary-only result files.
"""

from __future__ import annotations

import csv
from pathlib import Path

import numpy as np
from scipy.io import loadmat

ROOT = Path(__file__).resolve().parents[1]
SEEDS = range(101, 111)
PROTOCOLS = ("EER-RL", "EER-DRL", "EER-AC", "EER-H")
WINDOWS = (25, 50, 100)
THRESHOLDS = (0.7, 0.8, 0.9)


def deliveries(protocol: str, seed: int) -> np.ndarray:
    if protocol == "EER-H":
        path = ROOT / "results" / "adhoc" / "metric_traces" / f"heuristic_trace_N100_EERH_s{seed}.mat"
    else:
        tag = protocol.replace("-", "")
        path = ROOT / "results" / "main" / f"main_N100_{tag}_s{seed}.mat"
    return np.asarray(loadmat(path, simplify_cells=True)["tr"]["deliv"], dtype=float)


def service_lifetime(delivered: np.ndarray, window: int, threshold: float) -> int:
    cumulative = np.r_[0.0, np.cumsum(delivered)]
    end = np.arange(1, len(delivered) + 1)
    start = np.maximum(0, end - window)
    share = (cumulative[end] - cumulative[start]) / (100 * (end - start))
    crossing = np.flatnonzero(share >= threshold)
    if len(crossing) == 0:
        return 0
    if crossing[-1] == len(delivered) - 1:
        raise ValueError("service lifetime is right-censored at the simulation horizon")
    return int(crossing[-1] + 1)


def main() -> None:
    traces = {(protocol, seed): deliveries(protocol, seed)
              for protocol in PROTOCOLS for seed in SEEDS}
    rows = []
    for window in WINDOWS:
        for threshold in THRESHOLDS:
            result = {protocol: np.array([service_lifetime(traces[protocol, seed], window, threshold)
                                          for seed in SEEDS], dtype=float)
                      for protocol in PROTOCOLS}
            for protocol in PROTOCOLS:
                values = result[protocol]
                rows.append({
                    "window_rounds": window,
                    "served_threshold": threshold,
                    "protocol": protocol,
                    "mean_round": values.mean(),
                    "sd_round": values.std(ddof=1),
                    "median_round": np.median(values),
                    "ac_minus_comparator_mean_round": result["EER-AC"].mean() - values.mean(),
                })
    out = ROOT / "results" / "adhoc" / "summary_service_sensitivity.csv"
    with out.open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=rows[0].keys())
        writer.writeheader()
        writer.writerows(rows)
    for row in rows:
        if row["window_rounds"] == 50:
            print(row)
    print(out)


if __name__ == "__main__":
    main()
