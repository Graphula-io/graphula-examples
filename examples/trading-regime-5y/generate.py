#!/usr/bin/env python3
"""Clean-room deterministic 5-year synthetic multi-ticker corpus generator for Graphula.

Generates 5 fictional tickers (QK-01..QK-05) across 1,260 weekdays (2021-01-04..2025-12-31)
using stdlib Python only, serialized as exact decimal strings (zero raw JSON floats).
Emits 10-day purged time-ordered JSONL splits:
  - train_2021_2023.jsonl  (calm regime)
  - calib_2024.jsonl       (calm validation year)
  - shock_2025_h1.jsonl    (2025 volatility-shock regime)
  - test_2025_h2.jsonl     (held-out future test window)
  - shuffled_train.jsonl / shuffled_test.jsonl (anti-pattern reference split)
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import math
import pathlib
import random
from decimal import Decimal

TICKERS = [
    ("QK-01", 100.0, 0.00025, 0.0095),
    ("QK-02", 80.0, 0.00040, 0.0110),
    ("QK-03", 140.0, 0.00015, 0.0105),
    ("QK-04", 60.0, 0.00050, 0.0120),
    ("QK-05", 115.0, 0.00030, 0.0090),
]

HORIZON_DAYS = 10
RETURN_BAND_PCT = 3.0


def weekdays(start: dt.date, end: dt.date) -> list[dt.date]:
    days: list[dt.date] = []
    cur = start
    while cur <= end:
        if cur.weekday() < 5:
            days.append(cur)
        cur += dt.timedelta(days=1)
    return days


def q2(x: float) -> str:
    return f"{Decimal(str(round(x, 2))):.2f}"


def clamp(x: float, lo: float, hi: float) -> float:
    return max(lo, min(hi, x))


def generate(out_dir: pathlib.Path) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    rng = random.Random(20261205)

    dates = weekdays(dt.date(2020, 9, 24), dt.date(2025, 12, 31))
    n = len(dates)

    mkt_ret: list[float] = []
    for d in dates:
        vol_mult = 1.0
        if d.year == 2025:
            vol_mult = 1.75
            if d.month in (3, 4, 9, 10):
                vol_mult = 2.65
        mkt_ret.append(rng.gauss(0.0002, 0.0065 * vol_mult))

    all_rows: list[tuple[dt.date, dict]] = []

    for sym, p0, drift, base_vol in TICKERS:
        closes = [p0]
        vols = [1_000_000.0]
        rets = [0.0]

        for t in range(1, n):
            d = dates[t]
            vol_mult = 1.0
            if d.year == 2025:
                vol_mult = 1.65
                if d.month in (3, 4, 9, 10):
                    vol_mult = 2.55

            planted = 0.0
            if t >= 60:
                win60 = closes[t - 60 : t]
                lo60, hi60 = min(win60), max(win60)
                span = max(hi60 - lo60, 1e-6)
                pos = (closes[t - 1] - lo60) / span
                if pos <= 0.15:
                    planted = 0.0042
                elif pos >= 0.85:
                    planted = -0.0042

            r = drift + 0.65 * mkt_ret[t] + rng.gauss(0.0, base_vol * vol_mult) + planted
            r = clamp(r, -0.14, 0.14)
            closes.append(closes[-1] * (1.0 + r))
            rets.append(r)
            vols.append(max(200_000.0, 1_000_000.0 * math.exp(rng.gauss(0.0, 0.30) + abs(r) * 18.0)))

        for t in range(60, n - HORIZON_DAYS):
            d = dates[t]
            if d.year < 2021:
                continue

            win20_r = rets[t - 19 : t + 1]
            mean_r = sum(win20_r) / 20.0
            var_r = sum((x - mean_r) ** 2 for x in win20_r) / 20.0
            ann_vol = math.sqrt(var_r) * math.sqrt(252.0) * 100.0

            win60 = closes[t - 59 : t + 1]
            lo60, hi60 = min(win60), max(win60)
            span60 = max(hi60 - lo60, 1e-6)
            band_pos = clamp(((closes[t] - lo60) / span60) * 100.0, 0.0, 100.0)

            ret20_pct = ((closes[t] / closes[t - 20]) - 1.0) * 100.0
            ret5_pct = ((closes[t] / closes[t - 5]) - 1.0) * 100.0

            mean_rev_score = clamp((50.0 - band_pos) * 1.6 - ret5_pct * 4.5, -100.0, 100.0)
            trend_score = clamp(ret20_pct * 6.0, -100.0, 100.0)

            avg_vol20 = sum(vols[t - 19 : t + 1]) / 20.0
            vol_surge = clamp((vols[t] / max(avg_vol20, 1.0)) * 100.0, 0.0, 400.0)

            fwd_ret_pct = ((closes[t + HORIZON_DAYS] / closes[t]) - 1.0) * 100.0
            if fwd_ret_pct > RETURN_BAND_PCT:
                label = "buy"
            elif fwd_ret_pct < -RETURN_BAND_PCT:
                label = "sell"
            else:
                label = "hold"

            rec = {
                "id": f"{sym}/{d.isoformat()}",
                "circumstances": {"risk_override": "normal"},
                "params": {
                    "mean_rev_score": q2(mean_rev_score),
                    "trend_score": q2(trend_score),
                    "realized_vol_20d": q2(clamp(ann_vol, 0.0, 50.0)),
                    "band_pos_pct": q2(band_pos),
                    "volume_surge_pct": q2(vol_surge),
                },
                "expected": {"verdict": label},
            }
            all_rows.append((d, rec))

    unique_dates = sorted({d for d, _ in all_rows})
    date_idx = {d: i for i, d in enumerate(unique_dates)}

    def boundary_idx(year: int, month: int, day: int) -> int:
        target = dt.date(year, month, day)
        for i, d in enumerate(unique_dates):
            if d >= target:
                return i
        return len(unique_dates)

    b_2024 = boundary_idx(2024, 1, 1)
    b_2025 = boundary_idx(2025, 1, 1)
    b_2025_h2 = boundary_idx(2025, 7, 1)

    splits: dict[str, list[dict]] = {
        "train_2021_2023.jsonl": [],
        "calib_2024.jsonl": [],
        "shock_2025_h1.jsonl": [],
        "test_2025_h2.jsonl": [],
    }
    pool_2021_2024: list[dict] = []

    for d, rec in all_rows:
        idx = date_idx[d]
        if idx < b_2024 - HORIZON_DAYS:
            splits["train_2021_2023.jsonl"].append(rec)
            pool_2021_2024.append(rec)
        elif b_2024 <= idx < b_2025 - HORIZON_DAYS:
            splits["calib_2024.jsonl"].append(rec)
            pool_2021_2024.append(rec)
        elif b_2025 <= idx < b_2025_h2 - HORIZON_DAYS:
            splits["shock_2025_h1.jsonl"].append(rec)
        elif idx >= b_2025_h2:
            splits["test_2025_h2.jsonl"].append(rec)

    shuf = list(pool_2021_2024)
    rng_shuf = random.Random(999111)
    rng_shuf.shuffle(shuf)
    cut = int(len(shuf) * 0.75)
    splits["shuffled_train.jsonl"] = shuf[:cut]
    splits["shuffled_test.jsonl"] = shuf[cut:]

    for fname, rows in splits.items():
        p = out_dir / fname
        with p.open("w", encoding="utf-8") as f:
            for r in rows:
                f.write(json.dumps(r, separators=(",", ":")) + "\n")


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate synthetic 5-year trading corpus.")
    parser.add_argument(
        "--out-dir",
        type=pathlib.Path,
        default=pathlib.Path(__file__).resolve().parent / "out" / "data",
        help="Destination directory for JSONL splits",
    )
    args = parser.parse_args()
    generate(args.out_dir)


if __name__ == "__main__":
    main()
