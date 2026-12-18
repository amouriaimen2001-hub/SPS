"""Test exact de Fisher : proportion de variants pathogènes, MYH7 vs MYBPC3."""
import argparse
import csv
import json
import math
import sys
from pathlib import Path

import matplotlib

matplotlib.use("Agg")  # fonctionne sans écran (cron, machine vierge)
import matplotlib.pyplot as plt
from scipy.stats import fisher_exact

GENES = ["MYH7", "MYBPC3"]
CLASSES = ["pathogenic", "other"]


def count_table(path):
    """Lit le TSV (gene, class) et compte les variants."""
    counts = {g: {c: 0 for c in CLASSES} for g in GENES}
    with open(path, newline="", encoding="utf-8") as handle:
        for row in csv.DictReader(handle, delimiter="\t"):
            counts[row["gene"]][row["class"]] += 1
    return counts


def analyze(counts):
    """Calcule les proportions, l'odds ratio (MYH7 / MYBPC3) et la p-value."""
    for gene in GENES:
        if sum(counts[gene].values()) == 0:
            raise ValueError(f"aucun variant pour {gene}")
    table = [[counts[g][c] for c in CLASSES] for g in GENES]
    odds_ratio, p_value = fisher_exact(table)
    return {
        "counts": counts,
        "proportions": {
            g: counts[g]["pathogenic"] / sum(counts[g].values()) for g in GENES
        },
        # JSON n'accepte pas l'infini : on écrit null dans ce cas
        "odds_ratio_MYH7_vs_MYBPC3": float(odds_ratio) if math.isfinite(odds_ratio) else None,
        "p_value": float(p_value),
    }


def plot(results, path):
    """Génère le diagramme en barres des proportions pathogènes par gène."""
    values = [results["proportions"][g] for g in GENES]
    sizes = [sum(results["counts"][g].values()) for g in GENES]
    labels = [f"{g}\n(n = {n})" for g, n in zip(GENES, sizes)]
    odds = results["odds_ratio_MYH7_vs_MYBPC3"]
    odds_text = "infini" if odds is None else f"{odds:.2f}"

    fig, ax = plt.subplots(figsize=(5, 4.5))
    bars = ax.bar(labels, values, color="#4c72b0")
    ax.bar_label(bars, labels=[f"{v:.1%}" for v in values])
    ax.set_ylim(0, 1.08)
    ax.set_yticks([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
    ax.set_ylabel("Proportion de variants pathogènes")
    ax.set_title(
        "ClinVar, cardiomyopathies (GRCh38)\n"
        f"odds ratio = {odds_text}, p = {results['p_value']:.1e}",
        fontsize=10,
    )
    fig.tight_layout()
    fig.savefig(path, dpi=150)
    plt.close(fig)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True, help="TSV gene/class")
    parser.add_argument("--outdir", required=True, help="dossier des résultats")
    args = parser.parse_args()

    outdir = Path(args.outdir)
    outdir.mkdir(parents=True, exist_ok=True)
    try:
        results = analyze(count_table(args.input))
    except (OSError, KeyError, ValueError) as error:
        sys.exit(f"analyze.py : {error}")

    (outdir / "stats.json").write_text(json.dumps(results, indent=2) + "\n", encoding="utf-8")
    plot(results, outdir / "figure_01.png")


if __name__ == "__main__":
    main()
