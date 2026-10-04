"""Publication figures derived from the EER-AC manuscript and saved run data."""

from pathlib import Path
import csv

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Arc, Circle, FancyArrowPatch, FancyBboxPatch, Rectangle
from matplotlib.lines import Line2D
import numpy as np
from scipy.io import loadmat


ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT
OUT = ROOT / "figures"
NAVY = "#19364F"
BLUE = "#1B718E"
TEAL = "#168A80"
AMBER = "#D88C2F"
RED = "#B55045"
GRAY = "#8C989F"
PALE = "#E8EFF2"

plt.rcParams.update({
    "font.family": "DejaVu Sans",
    "font.size": 8.5,
    "axes.labelsize": 8.5,
    "axes.titlesize": 9.5,
    "pdf.fonttype": 42,
    "ps.fonttype": 42,
    "savefig.facecolor": "white",
})


def save(fig, stem):
    fig.savefig(OUT / f"{stem}.pdf", bbox_inches="tight", pad_inches=0.04)
    fig.savefig(OUT / f"{stem}.png", dpi=250, bbox_inches="tight", pad_inches=0.04)
    plt.close(fig)


def arrow(ax, start, end, color, lw=1.5, style="-"):
    ax.add_patch(FancyArrowPatch(start, end, arrowstyle="-|>", mutation_scale=8,
                                 linewidth=lw, color=color, linestyle=style,
                                 shrinkA=5, shrinkB=5, zorder=3))


def draw_network(ax, failed=False):
    ax.set_xlim(0, 100)
    ax.set_ylim(30, 100)
    ax.set_aspect("equal")
    ax.set_xticks([])
    ax.set_yticks([])
    for spine in ax.spines.values():
        spine.set_color("#CBD5D9")
    bs = (50, 50)
    left_ch, left_relay = (23, 71), (37, 59)
    right_ch, right_relay = (78, 70), (63, 59)
    members_l = [(12, 82), (18, 88), (11, 67)]
    members_r = [(87, 82), (88, 63)]
    ax.add_patch(Circle(bs, 20, fill=False, linestyle=(0, (3, 2)),
                        linewidth=0.9, edgecolor=GRAY, zorder=1))
    ax.add_patch(Circle(left_ch, 17, color=AMBER if failed else BLUE,
                        alpha=0.055, linewidth=0))
    ax.add_patch(Circle(right_ch, 17, color=BLUE, alpha=0.055, linewidth=0))
    for m in members_l:
        arrow(ax, m, left_ch, AMBER if failed else BLUE, lw=0.95)
    for m in members_r:
        arrow(ax, m, right_ch, BLUE, lw=0.95)
    if failed:
        ax.plot(*left_relay, marker="x", color=RED, markersize=11,
                markeredgewidth=2.2, zorder=5)
        ax.plot([left_ch[0]+4, left_relay[0]-4],
                [left_ch[1]-3, left_relay[1]+3],
                color=RED, linestyle=(0, (2, 2)), linewidth=1.5)
        ax.text(8, 39, "alive but\nstranded", color=AMBER, fontsize=8,
                fontweight="bold", ha="left")
        ax.annotate("", xy=left_ch, xytext=(27, 49),
                    arrowprops=dict(arrowstyle="-", color=AMBER, lw=0.8))
    else:
        arrow(ax, left_ch, left_relay, BLUE)
        arrow(ax, left_relay, bs, BLUE)
        ax.scatter(*left_relay, s=70, marker="D", color=TEAL,
                   edgecolor="white", linewidth=0.8, zorder=5)
    arrow(ax, right_ch, right_relay, BLUE)
    arrow(ax, right_relay, bs, BLUE)
    ax.scatter(*right_relay, s=70, marker="D", color=TEAL,
               edgecolor="white", linewidth=0.8, zorder=5)
    for m in members_l:
        ax.scatter(*m, s=33, facecolor="white", edgecolor=AMBER if failed else BLUE,
                   linewidth=1.1, zorder=5)
    for m in members_r:
        ax.scatter(*m, s=33, facecolor="white", edgecolor=BLUE,
                   linewidth=1.1, zorder=5)
    for p, c in [(left_ch, AMBER if failed else BLUE), (right_ch, BLUE)]:
        ax.scatter(*p, s=110, marker="s", color=c, edgecolor="white",
                   linewidth=0.8, zorder=6)
    ax.scatter(*bs, s=230, marker="*", color=NAVY, edgecolor="white",
               linewidth=0.5, zorder=7)
    ax.text(50, 42, "BS", ha="center", color=NAVY, fontweight="bold")
    ax.text(22, 62, "CH", ha="center", color=AMBER if failed else BLUE,
            fontweight="bold")
    ax.text(78, 61, "CH", ha="center", color=BLUE, fontweight="bold")
    ax.text(50, 92, "sink-adjacent region", color=GRAY, ha="center", fontsize=7.6)


def architecture():
    fig, axes = plt.subplots(1, 2, figsize=(7.08, 2.26))
    for ax, fail in zip(axes, [False, True]):
        draw_network(ax, fail)
    axes[0].set_title("(a) Clustered forwarding", color=NAVY, fontweight="bold", pad=7)
    axes[1].set_title("(b) Relay failure creates a routing void",
                      color=NAVY, fontweight="bold", pad=7)
    fig.subplots_adjust(left=0.04, right=0.98, top=0.86, bottom=0.03, wspace=0.10)
    save(fig, "fig_architecture")


def study_design():
    fig, ax = plt.subplots(figsize=(7.08, 2.06))
    ax.set_xlim(0, 100)
    ax.set_ylim(0, 34)
    ax.axis("off")
    centers = [12.5, 37.5, 62.5, 87.5]
    stages = [
        ("VALIDATION", "N=100: seeds 1–5", "N=200: seeds 1–3", BLUE),
        ("EQUAL TUNING", "2 caps × 6 thresholds", "EER-DRL and EER-AC", TEAL),
        ("HELD-OUT TEST", "N=50, 100, 200, 500", "seeds 101–110", BLUE),
        ("PAIRED ANALYSIS", "delivery · energy · L₈₀", "exact signed-rank test", NAVY),
    ]
    for cx, (title, line1, line2, c) in zip(centers, stages):
        ax.add_patch(FancyBboxPatch((cx-10.7, 4), 21.4, 28.2,
                                   boxstyle="round,pad=0.25,rounding_size=1.2",
                                   facecolor="white", edgecolor="#C9D5DA",
                                   linewidth=0.8, zorder=0))
        ax.add_patch(Rectangle((cx-10.45, 28.3), 20.9, 3.7,
                               facecolor=c, edgecolor="none", zorder=1))
        ax.text(cx, 30.1, title, ha="center", va="center", color="white",
                fontsize=7.8, fontweight="bold", zorder=2)
        ax.add_patch(Circle((cx, 20.8), 5.1, facecolor=PALE, edgecolor="none", zorder=1))
        ax.text(cx, 11.6, line1, ha="center", va="center", color=NAVY,
                fontsize=7.25, zorder=2)
        ax.text(cx, 7.1, line2, ha="center", va="center", color=NAVY,
                fontsize=7.25, zorder=2)

    # Validation icon: a small field with sensor nodes and a central BS.
    cx = centers[0]
    nodes = [(cx-3.0, 22.6), (cx-2.1, 18.8), (cx+2.8, 23.0), (cx+2.4, 18.5)]
    for x, y in nodes:
        ax.plot([x, cx], [y, 20.8], color=BLUE, linewidth=0.85, alpha=0.72, zorder=2)
        ax.add_patch(Circle((x, y), 0.53, facecolor="white", edgecolor=BLUE,
                            linewidth=1.2, zorder=3))
    ax.scatter(cx, 20.8, marker="*", s=105, color=NAVY, zorder=4)

    # Tuning icon: all 2 × 6 parameter combinations, with one selected.
    cx = centers[1]
    for row in range(2):
        for col in range(6):
            selected = (row, col) == (1, 4)
            ax.add_patch(FancyBboxPatch((cx-3.8 + col*1.24, 19.0 + row*2.0),
                                       0.85, 1.25,
                                       boxstyle="round,pad=0.05,rounding_size=0.16",
                                       facecolor=TEAL if selected else "white",
                                       edgecolor=TEAL, linewidth=0.9, zorder=3))

    # Held-out test icon: a lock over the test deployment symbols.
    cx = centers[2]
    ax.add_patch(Arc((cx, 22.0), 4.2, 4.2, theta1=0, theta2=180,
                     color=BLUE, linewidth=1.6, zorder=3))
    ax.add_patch(FancyBboxPatch((cx-2.7, 18.2), 5.4, 4.2,
                               boxstyle="round,pad=0.1,rounding_size=0.35",
                               facecolor=BLUE, edgecolor=BLUE, zorder=3))
    ax.add_patch(Circle((cx, 20.7), 0.46, facecolor="white", edgecolor="none", zorder=4))
    ax.plot([cx, cx], [20.4, 19.1], color="white", linewidth=1.05, zorder=4)

    # Comparison icon: paired outcomes joined within the same deployment.
    cx = centers[3]
    ys_left = [18.8, 21.1, 23.5]
    ys_right = [20.0, 22.8, 24.1]
    for yl, yr in zip(ys_left, ys_right):
        ax.plot([cx-2.8, cx+2.8], [yl, yr], color=GRAY,
                linewidth=0.9, zorder=2)
        ax.add_patch(Circle((cx-2.8, yl), 0.55, facecolor="white",
                            edgecolor=NAVY, linewidth=1.15, zorder=3))
        ax.add_patch(Circle((cx+2.8, yr), 0.55, facecolor=TEAL,
                            edgecolor=TEAL, linewidth=1.15, zorder=3))

    for x in [23.3, 48.3, 73.3]:
        ax.add_patch(FancyArrowPatch((x, 20.8), (x+3.4, 20.8),
                                     arrowstyle="-|>", mutation_scale=10,
                                     linewidth=1.15, color=GRAY, zorder=5))
    ax.text(50, 1.2, "EER-RL keeps its specified settings  ·  Test deployments are excluded from tuning",
            ha="center", va="center", fontsize=7.3, color="#52626B")
    save(fig, "fig_study_design")


def reachable_mask(xy, alive, radius=20.0):
    dist_bs = np.linalg.norm(xy - np.array([50.0, 50.0]), axis=1)
    dist = np.linalg.norm(xy[:, None, :] - xy[None, :, :], axis=2)
    reachable = np.zeros(len(xy), dtype=bool)
    for i in np.argsort(dist_bs):
        if not alive[i]:
            continue
        if dist_bs[i] <= radius:
            reachable[i] = True
        else:
            reachable[i] = np.any(reachable & (dist[i] <= radius) &
                                  (dist_bs < dist_bs[i]))
    return reachable


def connectivity():
    with open(REPO / "data/topologies/N100_seed101.csv", newline="") as f:
        rows = list(csv.DictReader(f))
    xy = np.array([[float(r["x_m"]), float(r["y_m"])] for r in rows])
    run = loadmat(REPO / "results/main/main_N100_EERAC_s101.mat",
                  squeeze_me=True, struct_as_record=False)
    snap = run["extra"]
    assert int(run["S"].L80) == 1583
    fig, axes = plt.subplots(1, 2, figsize=(7.08, 3.50))
    for ax, round_ in zip(axes, [1500, 2000]):
        idx = np.where(np.asarray(snap.snapRounds) == round_)[0].item()
        alive = snap.snapE[:, idx] > 0
        connected = reachable_mask(xy, alive)
        stranded = alive & ~connected
        dead = ~alive
        observed = int(run["tr"].deliv[round_-1])
        assert observed == np.count_nonzero(connected), (round_, observed, connected.sum())
        ax.add_patch(Circle((50, 50), 20, fill=False, edgecolor=GRAY,
                            linewidth=0.85, linestyle=(0, (3, 2)), zorder=1))
        ax.scatter(xy[dead, 0], xy[dead, 1], marker="x", s=38,
                   color=GRAY, linewidth=1.25, zorder=2)
        ax.scatter(xy[connected, 0], xy[connected, 1], s=41,
                   color=TEAL, edgecolor="white", linewidth=0.45, zorder=3)
        ax.scatter(xy[stranded, 0], xy[stranded, 1], s=45,
                   color=AMBER, edgecolor="white", linewidth=0.45, zorder=4)
        ax.scatter(50, 50, marker="*", s=210, color=NAVY,
                   edgecolor="white", linewidth=0.5, zorder=5)
        ax.set(xlim=(0, 100), ylim=(0, 100), xlabel="x (m)", ylabel="y (m)")
        ax.set_aspect("equal")
        ax.tick_params(labelsize=7.7, length=2.5, color=GRAY)
        for sp in ax.spines.values():
            sp.set_color("#8E9CA4")
        panel = "(a)" if round_ == 1500 else "(b)"
        ax.set_title(f"{panel} Round {round_}: {alive.sum()} alive, {connected.sum()} connected",
                     fontsize=9.0, color=NAVY, fontweight="bold", pad=5)
    handles = [
        Line2D([0], [0], marker="o", linestyle="", markerfacecolor=TEAL,
               markeredgecolor="white", markersize=7, label="Alive, path to BS"),
        Line2D([0], [0], marker="o", linestyle="", markerfacecolor=AMBER,
               markeredgecolor="white", markersize=7, label="Alive, no path"),
        Line2D([0], [0], marker="x", linestyle="", color=GRAY,
               markersize=7, label="Dead"),
        Line2D([0], [0], marker="*", linestyle="", markerfacecolor=NAVY,
               markeredgecolor="white", markersize=10, label="BS"),
    ]
    fig.legend(handles=handles, loc="upper center", ncol=4, frameon=False,
               bbox_to_anchor=(0.5, 1.0), fontsize=8.0,
               handletextpad=0.25, columnspacing=1.5)
    fig.subplots_adjust(left=0.07, right=0.98, top=0.86, bottom=0.11, wspace=0.19)
    save(fig, "fig_connectivity")


if __name__ == "__main__":
    architecture()
    study_design()
    connectivity()
    print("Created three figures in", OUT)
