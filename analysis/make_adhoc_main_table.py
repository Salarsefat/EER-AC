"""Print the expanded four-protocol principal-results LaTeX table."""

from pathlib import Path
import csv
import numpy as np
from scipy.io import loadmat

ROOT = Path(__file__).resolve().parents[1]
FIELDS = ("FND", "HND", "L80", "delivered", "PDR", "EperReading", "jain1000")
PROTOCOLS = ("EER-RL", "EER-DRL", "EER-AC", "EER-H")
SUMMARY_NAMES = {"delivered": "Delivered", "EperReading": "EperRead", "jain1000": "Jain1000"}
SUMMARY = {(int(r["N"]), r["protocol"], r["metric"]): (float(r["mean"]), float(r["std"]))
           for r in csv.DictReader((ROOT / "results" / "main_summary.csv").open())}


def value(proto: str, n: int, seed: int, field: str) -> float:
    if proto == "EER-H":
        path = ROOT / "results" / "adhoc" / f"heuristic_N{n}_EERH_s{seed}.mat"
    else:
        path = ROOT / "results" / "main" / f"main_N{n}_{proto.replace('-', '')}_s{seed}.mat"
    return float(loadmat(path, simplify_cells=True)["S"][field])


print(r"\begin{table*}[!t]")
print(r"\centering")
print(r"\caption{Principal results across ten test deployments (mean $\pm$ standard deviation). Bold marks the best mean within each network size. Delivered readings are in thousands; energy per delivered reading is in mJ. EER-H is the nonlearned energy-aware baseline.}")
print(r"\label{tab:main}")
print(r"\setlength{\tabcolsep}{4pt}")
print(r"\begin{tabular}{@{}lccccccc@{}}")
print(r"\toprule")
print(r"Protocol & FND & HND & $L_{80}$ & Delivered ($\times10^3$) & PDR & Energy/reading & Jain (r.\ 1000) \\")
print(r"\midrule")
for n in (50, 100, 200, 500):
    means = np.zeros((len(PROTOCOLS), len(FIELDS)))
    stds = np.zeros_like(means)
    for i, proto in enumerate(PROTOCOLS):
        for j, field in enumerate(FIELDS):
            if proto == "EER-H":
                x = np.array([value(proto, n, s, field) for s in range(101, 111)])
                means[i, j] = np.mean(x)
                stds[i, j] = np.std(x, ddof=1)
            else:
                means[i, j], stds[i, j] = SUMMARY[n, proto, SUMMARY_NAMES.get(field, field)]
            if field == "delivered" and proto == "EER-H":
                means[i, j] /= 1000
                stds[i, j] /= 1000
    if n != 50:
        print(r"\midrule")
    print(rf"\multicolumn{{8}}{{l}}{{\textit{{N = {n} nodes}}}}\\")
    best = [int(np.argmin(means[:, j]) if FIELDS[j] == "EperReading" else np.argmax(means[:, j]))
            for j in range(len(FIELDS))]
    for i, proto in enumerate(PROTOCOLS):
        cells = []
        for j, field in enumerate(FIELDS):
            fmt = "{:.0f}" if field in ("FND", "HND", "L80") else ("{:.1f}" if field == "delivered" else "{:.3f}")
            cell = fmt.format(means[i, j]) + r" $\pm$ " + fmt.format(stds[i, j])
            if i == best[j]:
                cell = r"\textbf{" + cell + "}"
            cells.append(cell)
        print(proto + " & " + " & ".join(cells) + r"\\")
print(r"\bottomrule")
print(r"\end{tabular}")
print(r"\end{table*}")
