#!/usr/bin/env python3
"""Section 8 M4 route benchmark (5 comparable headless runs).

Reports median, p95, p99, and worst timings for the entire process including startup, gameplay, save and reload. See tests/perf/run_perf.py for individual save latency.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import statistics
import subprocess
import tempfile
import time


REMAKE_ROOT = Path(__file__).resolve().parent.parent
GAME_DIR = REMAKE_ROOT / "game"
TESTS_DIR = REMAKE_ROOT / "tests"
DEFAULT_GODOT = Path("/home/ubuntu/.cache/godot-4.8/Godot_v4.8-stable_linux.arm64")


def percentile(values: list[float], p: float) -> float:
    if not values:
        return 0.0
    ordered = sorted(values)
    idx = min(len(ordered) - 1, max(0, int(round((p / 100.0) * (len(ordered) - 1)))))
    return ordered[idx]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--bin", default=str(DEFAULT_GODOT), help="Godot or exported standalone binary")
    parser.add_argument("--runs", type=int, default=5, help="Number of comparable runs (minimum 5)")
    parser.add_argument("--exported", action="store_true", help="Treat --bin as standalone exported binary")
    args = parser.parse_args()

    binary = Path(args.bin).resolve()
    runs = max(5, args.runs)
    durations_ms: list[float] = []

    with tempfile.TemporaryDirectory(prefix="hp2_remake_perf_") as tmp:
        tmp_path = Path(tmp)
        for i in range(runs):
            env = os.environ.copy()
            env["HP2_REMAKE_SAVE_DIR"] = str(tmp_path / f"run_{i}")
            cmd = [str(binary), "--headless"]
            if not args.exported:
                cmd += ["--path", str(GAME_DIR)]
            cmd += ["--", "--run-test", str(TESTS_DIR / "test_m4_full_campaign.gd")]

            t0 = time.perf_counter()
            proc = subprocess.run(cmd, cwd=str(REMAKE_ROOT), env=env, text=True, capture_output=True, timeout=90)
            elapsed_ms = (time.perf_counter() - t0) * 1000.0
            if proc.returncode != 0 or "TEST_PASS:" not in proc.stdout or "ERROR:" in proc.stderr:
                raise SystemExit(f"Benchmark run {i + 1} failed:\n{proc.stdout}\n{proc.stderr}")
            durations_ms.append(elapsed_ms)

    report = {
        "binary": str(binary),
        "workload": "m4_scripted_route_with_save_and_reload",
        "runs": runs,
        "durations_ms": [round(x, 2) for x in durations_ms],
        "median_ms": round(statistics.median(durations_ms), 2),
        "p95_ms": round(percentile(durations_ms, 95.0), 2),
        "p99_ms": round(percentile(durations_ms, 99.0), 2),
        "worst_ms": round(max(durations_ms), 2),
    }
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
