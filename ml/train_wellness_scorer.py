#!/usr/bin/env python3
"""Train an interpretable Logistic Regression wellness scorer using ONLY the
Python standard library (csv, json, math, random, statistics).

Outputs weights, standardization stats, and tier thresholds to both:
  - assets/ml/wellness_scorer.json
  - backend/wellness_scorer.json

Optional usage with the Mendeley Older Adult Gait & Fall Risk dataset:
  python ml/train_wellness_scorer.py --csv path/to/dataset.csv
"""

from __future__ import annotations

import argparse
import csv
import json
import math
from pathlib import Path
import random
import statistics

FEATURES = [
    "gait_speed_mps",
    "cadence_spm",
    "symmetry_pct",
    "stride_cv_pct",
    "reaction_ms",
    "digit_span_max",
    "dual_task_cost_pct",
]

# Higher value means better wellness for +1, lower value means better for -1.
FEATURE_DIRECTION = {
    "gait_speed_mps": 1.0,
    "cadence_spm": 1.0,
    "symmetry_pct": 1.0,
    "stride_cv_pct": -1.0,
    "reaction_ms": -1.0,
    "digit_span_max": 1.0,
    "dual_task_cost_pct": -1.0,
}

ROOT_DIR = Path(__file__).resolve().parent.parent
ASSET_OUTPUT = ROOT_DIR / "assets" / "ml" / "wellness_scorer.json"
BACKEND_OUTPUT = ROOT_DIR / "backend" / "wellness_scorer.json"


def _clamp(value: float, lo: float, hi: float) -> float:
    return max(lo, min(hi, value))


def _sigmoid(z: float) -> float:
    if z >= 0:
        exp_neg = math.exp(-z)
        return 1.0 / (1.0 + exp_neg)
    exp_pos = math.exp(z)
    return exp_pos / (1.0 + exp_pos)


def generate_synthetic_dataset(
    n_samples: int = 400, seed: int = 42
) -> list[tuple[list[float], int]]:
    """Deterministic 400-sample dataset calibrated to published SPPB/POMA-G
    and DUO-GAIT distributions for older adults."""
    rng = random.Random(seed)
    rows: list[tuple[list[float], int]] = []

    for i in range(n_samples):
        steady = 1 if i % 2 == 0 else 0
        if steady:
            gait_speed = _clamp(rng.gauss(1.02, 0.14), 0.55, 1.55)
            cadence = _clamp(rng.gauss(106.0, 9.0), 78.0, 132.0)
            symmetry = _clamp(rng.gauss(94.0, 3.2), 82.0, 99.5)
            stride_cv = _clamp(rng.gauss(3.2, 1.1), 1.0, 8.5)
            reaction_ms = _clamp(rng.gauss(410.0, 65.0), 250.0, 680.0)
            digit_span = float(round(_clamp(rng.gauss(5.1, 0.9), 3.0, 7.0)))
            dtc_pct = _clamp(rng.gauss(9.5, 4.8), -2.0, 26.0)
        else:
            gait_speed = _clamp(rng.gauss(0.72, 0.15), 0.35, 1.15)
            cadence = _clamp(rng.gauss(88.0, 10.5), 60.0, 116.0)
            symmetry = _clamp(rng.gauss(84.5, 5.5), 65.0, 96.0)
            stride_cv = _clamp(rng.gauss(7.6, 2.2), 2.5, 16.0)
            reaction_ms = _clamp(rng.gauss(610.0, 95.0), 360.0, 950.0)
            digit_span = float(round(_clamp(rng.gauss(3.7, 0.8), 2.0, 6.0)))
            dtc_pct = _clamp(rng.gauss(24.5, 7.5), 8.0, 52.0)

        rows.append(
            (
                [
                    gait_speed,
                    cadence,
                    symmetry,
                    stride_cv,
                    reaction_ms,
                    digit_span,
                    dtc_pct,
                ],
                steady,
            )
        )

    rng.shuffle(rows)
    return rows


def load_csv_dataset(csv_path: Path) -> list[tuple[list[float], int]]:
    """Loads an optional CSV containing the 7 numeric features and a binary
    target column (`steady`, `label`, or `target`)."""
    rows: list[tuple[list[float], int]] = []
    with csv_path.open("r", encoding="utf-8", newline="") as fh:
        reader = csv.DictReader(fh)
        for record in reader:
            try:
                feats = [float(record[name]) for name in FEATURES]
            except (KeyError, TypeError, ValueError):
                continue

            raw_label = (
                record.get("steady")
                or record.get("label")
                or record.get("target")
            )
            if raw_label is None:
                continue
            label = 1 if float(raw_label) >= 0.5 else 0
            rows.append((feats, label))

    if len(rows) < 20:
        raise ValueError(
            f"Expected at least 20 valid rows in {csv_path}, found {len(rows)}."
        )
    return rows


def compute_stats(
    samples: list[tuple[list[float], int]],
) -> tuple[list[float], list[float]]:
    n_features = len(FEATURES)
    means: list[float] = []
    stds: list[float] = []
    for idx in range(n_features):
        col = [x[idx] for x, _ in samples]
        mean = statistics.fmean(col)
        std = statistics.pstdev(col) or 1.0
        means.append(mean)
        stds.append(std)
    return means, stds


def standardize(
    samples: list[tuple[list[float], int]],
    means: list[float],
    stds: list[float],
) -> list[tuple[list[float], int]]:
    out: list[tuple[list[float], int]] = []
    for feats, label in samples:
        z = [(feats[i] - means[i]) / stds[i] for i in range(len(FEATURES))]
        out.append((z, label))
    return out


def train_logistic_regression(
    train_data: list[tuple[list[float], int]],
    epochs: int = 320,
    lr: float = 0.08,
    l2: float = 0.02,
) -> tuple[list[float], float]:
    n_features = len(FEATURES)
    weights = [0.0] * n_features
    bias = 0.0
    n = float(len(train_data))

    for _ in range(epochs):
        grad_w = [0.0] * n_features
        grad_b = 0.0
        for x, y in train_data:
            z = sum(weights[i] * x[i] for i in range(n_features)) + bias
            pred = _sigmoid(z)
            err = pred - float(y)
            for i in range(n_features):
                grad_w[i] += err * x[i]
            grad_b += err

        for i in range(n_features):
            weights[i] -= lr * ((grad_w[i] / n) + l2 * weights[i])
        bias -= lr * (grad_b / n)

    return weights, bias


def evaluate(
    data: list[tuple[list[float], int]],
    weights: list[float],
    bias: float,
) -> tuple[float, float]:
    preds: list[tuple[float, int]] = []
    correct = 0
    for x, y in data:
        z = sum(weights[i] * x[i] for i in range(len(FEATURES))) + bias
        prob = _sigmoid(z)
        preds.append((prob, y))
        if (1 if prob >= 0.5 else 0) == y:
            correct += 1

    accuracy = correct / len(data) if data else 0.0

    # ROC-AUC via pairwise Mann-Whitney U statistic
    pos = [p for p, y in preds if y == 1]
    neg = [p for p, y in preds if y == 0]
    if not pos or not neg:
        auc = 0.5
    else:
        wins = 0.0
        for pp in pos:
            for pn in neg:
                if pp > pn:
                    wins += 1.0
                elif pp == pn:
                    wins += 0.5
        auc = wins / (len(pos) * len(neg))

    return accuracy, auc


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Train GatiMitra explainable Logistic Regression wellness scorer."
    )
    parser.add_argument(
        "--csv",
        type=Path,
        default=None,
        help="Optional CSV path for Mendeley Older Adult Gait & Fall Risk dataset.",
    )
    args = parser.parse_args()

    if args.csv is not None:
        print(f"Loading CSV dataset from: {args.csv}")
        samples = load_csv_dataset(args.csv)
        source_name = args.csv.name
    else:
        print(
            "No --csv provided; generating deterministic 400-sample dataset "
            "calibrated to published SPPB/POMA-G + DUO-GAIT distributions."
        )
        samples = generate_synthetic_dataset(n_samples=400, seed=42)
        source_name = "synthetic_sppb_duogait_400"

    split_idx = int(len(samples) * 0.8)
    raw_train = samples[:split_idx]
    raw_test = samples[split_idx:]

    means, stds = compute_stats(raw_train)
    train_data = standardize(raw_train, means, stds)
    test_data = standardize(raw_test, means, stds)

    weights, bias = train_logistic_regression(train_data)
    train_acc, train_auc = evaluate(train_data, weights, bias)
    test_acc, test_auc = evaluate(test_data, weights, bias)

    print(
        f"Training complete ({source_name}, n={len(samples)}): "
        f"train_acc={train_acc:.3f}, train_auc={train_auc:.3f}, "
        f"test_acc={test_acc:.3f}, test_auc={test_auc:.3f}"
    )

    artifact = {
        "model_version": "gm-logreg-v1",
        "source": source_name,
        "features": FEATURES,
        "means": {FEATURES[i]: round(means[i], 4) for i in range(len(FEATURES))},
        "stds": {FEATURES[i]: round(stds[i], 4) for i in range(len(FEATURES))},
        "weights": {FEATURES[i]: round(weights[i], 4) for i in range(len(FEATURES))},
        "bias": round(bias, 4),
        "thresholds": {
            "green_min": 75,
            "amber_min": 50,
        },
        "metrics": {
            "n_samples": len(samples),
            "train_accuracy": round(train_acc, 4),
            "train_auc": round(train_auc, 4),
            "test_accuracy": round(test_acc, 4),
            "test_auc": round(test_auc, 4),
        },
    }

    encoded = json.dumps(artifact, indent=2) + "\n"
    for out_path in (ASSET_OUTPUT, BACKEND_OUTPUT):
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(encoded, encoding="utf-8")
        print(f"Exported model artifact -> {out_path}")


if __name__ == "__main__":
    main()
