"""Plot the saved EER-DRL and EER-AC validation-grid scores."""

import csv
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import Normalize
from matplotlib.patches import Rectangle
import numpy as np


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "results" / "tuning_summary.csv"
OUTPUT = ROOT / "figures" / "fig_tuning_heatmap"
PROTOCOLS = ("EER-DRL", "EER-AC")
THRESHOLDS = ("0", "0.05", "0.1", "0.2", "0.4", "0.6")
CAPS = ("0.1", "none")


def read_scores():
    with SOURCE.open(newline="") as handle:
        rows = list(csv.DictReader(handle))
    assert len(rows) == 24, "Expected 12 grid points for each protocol"
    scores = {}
    for protocol in PROTOCOLS:
        grid = np.empty((2, 6))
        for row_index, cap in enumerate(CAPS):
            for column_index, phi in enumerate(THRESHOLDS):
                key = f"rot{phi}-cap{cap}"
                matched = [row for row in rows if row["protocol"] == protocol and row["config"] == key]
                assert len(matched) == 1, (protocol, key)
                grid[row_index, column_index] = float(matched[0]["meanNormDelivered"])
        assert np.unravel_index(np.argmax(grid), grid.shape) == (1, 4), protocol
        scores[protocol] = grid
    return scores


def draw():
    scores = read_scores()
    plt.rcParams.update({
        "font.family": "DejaVu Sans",
        "font.size": 8.8,
        "pdf.fonttype": 42,
        "ps.fonttype": 42,
        "savefig.facecolor": "white",
    })
    figure = plt.figure(figsize=(7.12, 2.22))
    grid_spec = figure.add_gridspec(1, 3, width_ratios=[1, 1, 0.035],
                                    left=0.105, right=0.96, top=0.83,
                                    bottom=0.18, wspace=0.19)
    axes = [figure.add_subplot(grid_spec[0, i]) for i in range(2)]
    color_ax = figure.add_subplot(grid_spec[0, 2])
    scale = Normalize(vmin=0.75, vmax=1.0)
    cmap = plt.get_cmap("viridis")

    for panel, (ax, protocol) in enumerate(zip(axes, PROTOCOLS)):
        values = scores[protocol]
        image = ax.imshow(values, aspect="auto", cmap=cmap, norm=scale)
        ax.set_title(f"({chr(97 + panel)}) {protocol}", loc="left", pad=8,
                     fontsize=10, fontweight="bold", color="#19364F")
        ax.set_xticks(range(6), THRESHOLDS)
        ax.set_yticks(range(2), ("10% cap", "No cap") if panel == 0 else ("", ""))
        ax.set_xlabel(r"Hand-over threshold $\phi$", labelpad=6)
        ax.tick_params(length=0, pad=4)
        ax.set_xticks(np.arange(-0.5, 6, 1), minor=True)
        ax.set_yticks(np.arange(-0.5, 2, 1), minor=True)
        ax.grid(which="minor", color="white", linewidth=1.5)
        ax.tick_params(which="minor", bottom=False, left=False)
        for y in range(2):
            for x in range(6):
                score = values[y, x]
                rgba = cmap(scale(score))
                brightness = 0.2126 * rgba[0] + 0.7152 * rgba[1] + 0.0722 * rgba[2]
                ax.text(x, y, f"{score:.3f}", ha="center", va="center",
                        fontsize=8.3, fontweight="medium",
                        color="white" if brightness < 0.46 else "#102738")
        # The double outline survives both color and grayscale reproduction.
        ax.add_patch(Rectangle((3.5, 0.5), 1, 1, fill=False,
                               edgecolor="#102738", linewidth=2.2))
        for spine in ax.spines.values():
            spine.set_visible(False)

    bar = figure.colorbar(image, cax=color_ax, ticks=[0.75, 0.80, 0.85, 0.90, 0.95, 1.0])
    bar.ax.tick_params(labelsize=7.6, length=2)
    bar.outline.set_linewidth(0.5)
    figure.text(0.95, 0.88, "Normalized\ndelivered readings", ha="right",
                va="bottom", fontsize=8.2, color="#19364F")
    figure.savefig(OUTPUT.with_suffix(".pdf"), bbox_inches="tight", pad_inches=0.035)
    figure.savefig(OUTPUT.with_suffix(".png"), dpi=300, bbox_inches="tight", pad_inches=0.035)
    plt.close(figure)


if __name__ == "__main__":
    draw()
