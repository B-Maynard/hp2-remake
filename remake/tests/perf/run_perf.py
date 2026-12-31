#!/usr/bin/env python3
"""Repeatable performance benchmark for the remake.

Runs ``tests/perf/perf_probe.gd`` several times (default five, per the master
plan) against either the Godot editor binary + project, or an exported build,
and reports per visit:

  median / p95 / p99 frame time, worst hitch,
  peak static memory, load time and save latency.

Every run records the executable identity and host load so noisy runs can be
discarded. Headless runs measure CPU-side cost only (no GPU work happens);
pass ``--windowed`` on a machine with a display for representative numbers.

Results go to ``remake/exports/perf/`` (ignored by git) unless ``--out-dir``
is given.

Examples:
  python3 remake/tests/perf/run_perf.py
  python3 remake/tests/perf/run_perf.py --visits Adv1Willow,Entryhall_hub --runs 5
  python3 remake/tests/perf/run_perf.py --binary remake/exports/linux-arm64/hp2_remake.arm64
  python3 remake/tests/perf/run_perf.py --budget-ms 16.7   # fail if any visit p95 exceeds budget
"""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import shutil
import statistics
import subprocess
import sys
import tempfile

REMAKE_ROOT = Path(__file__).resolve().parents[2]
GAME_DIR = REMAKE_ROOT / "game"
PROBE = Path(__file__).resolve().parent / "perf_probe.gd"
DEFAULT_GODOT = Path.home() / ".cache/godot-4.8/Godot_v4.8-stable_linux.arm64"


def find_godot(explicit: str | None) -> Path:
    for candidate in (explicit, os.environ.get("GODOT4_BIN"), str(DEFAULT_GODOT), shutil.which("godot4"), shutil.which("godot")):
        if candidate and Path(candidate).is_file():
            return Path(candidate).resolve()
    raise SystemExit("Godot 4.8 binary not found; pass --godot or set GODOT4_BIN")


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def percentile(values: list[float], pct: float) -> float:
    if not values:
        return 0.0
    ordered = sorted(values)
    rank = pct / 100.0 * (len(ordered) - 1)
    lo, hi = int(rank), min(int(rank) + 1, len(ordered) - 1)
    return ordered[lo] + (ordered[hi] - ordered[lo]) * (rank - lo)


def run_once(cmd: list[str], cwd: Path, env: dict[str, str], timeout: int) -> dict:
    proc = subprocess.run(cmd, cwd=str(cwd), env=env, text=True, capture_output=True, timeout=timeout)
    if proc.returncode != 0 or "TEST_PASS:" not in proc.stdout or "ERROR:" in proc.stderr:
        sys.stderr.write(proc.stdout[-4000:] + proc.stderr[-4000:])
        raise SystemExit(f"PERF_FAIL: probe exited {proc.returncode}")
    return json.loads(Path(env["HP2_PERF_OUT"]).read_text(encoding="utf-8"))


def aggregate(runs: list[dict]) -> list[dict]:
    by_visit: dict[str, list[dict]] = {}
    order: list[str] = []
    for run in runs:
        for v in run["visits"]:
            if v["visit"] not in by_visit:
                order.append(v["visit"])
            by_visit.setdefault(v["visit"], []).append(v)
    rows = []
    for visit in order:
        entries = by_visit[visit]
        errors = sorted({e["error"] for e in entries if "error" in e})
        good = [e for e in entries if "error" not in e]
        if not good:
            rows.append({"visit": visit, "error": "; ".join(errors)})
            continue
        pooled = [s for e in good for s in e["frame_ms_samples"]]
        row = {
            "visit": visit,
            "runs": len(good),
            "frame_ms_median": percentile(pooled, 50),
            "frame_ms_p95": percentile(pooled, 95),
            "frame_ms_p99": percentile(pooled, 99),
            "frame_ms_worst": max(pooled),
            "run_median_spread_ms": max(e["frame_ms_median"] for e in good) - min(e["frame_ms_median"] for e in good),
            "load_ms_median": statistics.median(e["load_ms"] for e in good),
            "load_ms_worst": max(e["load_ms"] for e in good),
            "draw_calls_max": max(e["draw_calls_max"] for e in good),
            "nodes_max": max(e["nodes_max"] for e in good),
            "static_memory_mib_max": max(e["static_memory_bytes"] for e in good) / (1 << 20),
        }
        saves = [e["save_ms"] for e in good if "save_ms" in e]
        if saves:
            row["save_ms_median"] = statistics.median(saves)
            row["save_ms_worst"] = max(saves)
            row["save_all_ok"] = all(e.get("save_ok", False) for e in good if "save_ms" in e)
        if errors:
            row["partial_errors"] = errors
        rows.append(row)
    return rows


def render_markdown(meta: dict, rows: list[dict], budget: float | None) -> str:
    lines = [
        f"# Remake performance run · {meta['started_utc']}",
        "",
        f"- Executable: `{meta['executable']}` (sha256 `{meta['executable_sha256'][:16]}`)",
        f"- Engine: {meta['engine']} · renderer {meta['renderer']} · display {meta['display_server']}",
        f"- Host: {meta['host']} · {meta['processor_count']} logical CPUs · load before runs {meta['loadavg_before']}",
        f"- Runs: {meta['runs']} × {meta['sample_frames']} frames after {meta['warmup_frames']} warm-up frames",
    ]
    if meta.get("headless"):
        lines.append("- **Headless**: Fixed 60 Hz simulation with wall-clock samples. GPU performance unmeasured.")
    if meta.get("noisy"):
        lines.append("- **Noisy host**: load average exceeded CPU count during the run. Treat numbers as indicative.")
    lines += [
        "",
        "| Visit | Median ms | p95 ms | p99 ms | Worst ms | Run spread ms | Load ms | Save ms | Draw calls | Nodes | Static MiB |",
        "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
    ]
    for r in rows:
        if "error" in r:
            lines.append(f"| `{r['visit']}` | error: {r['error']} |" + " |" * 9)
            continue
        flag = " ⚠" if budget is not None and r["frame_ms_p95"] > budget else ""
        memory = f"{r['static_memory_mib_max']:.1f}" if r["static_memory_mib_max"] else "—"
        save = f"{r['save_ms_median']:.2f}" if "save_ms_median" in r else "—"
        lines.append(
            f"| `{r['visit']}`{flag} | {r['frame_ms_median']:.2f} | {r['frame_ms_p95']:.2f} | {r['frame_ms_p99']:.2f} | "
            f"{r['frame_ms_worst']:.2f} | {r['run_median_spread_ms']:.2f} | "
            f"{r['load_ms_median']:.1f} | {save} | {r['draw_calls_max']} | "
            f"{r['nodes_max']} | {memory} |"
        )
    return "\n".join(lines) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", default=None, help="Godot editor binary (project mode)")
    parser.add_argument("--binary", default=None, help="Exported game binary (export mode)")
    parser.add_argument("--visits", default="", help="Comma-separated visit IDs (default: all)")
    parser.add_argument("--runs", type=int, default=5)
    parser.add_argument("--frames", type=int, default=300)
    parser.add_argument("--warmup", type=int, default=30)
    parser.add_argument("--windowed", action="store_true", help="Run with a real window (needs a display)")
    parser.add_argument("--resolution", default="1920x1080", help="Window size for --windowed runs")
    parser.add_argument("--budget-ms", type=float, default=None, help="Fail if any visit p95 exceeds this")
    parser.add_argument("--out-dir", default=None)
    parser.add_argument("--timeout", type=int, default=600)
    args = parser.parse_args()

    if min(args.runs, args.frames, args.timeout) < 1 or args.warmup < 0:
        parser.error("runs, frames and timeout must be positive and warmup must be nonnegative")
    if args.budget_ms is not None and not 0 < args.budget_ms < math.inf:
        parser.error("budget must be positive and finite")
    if args.visits:
        visits = [v.strip() for v in args.visits.split(",")]
        if not all(visits) or len(set(visits)) != len(visits):
            parser.error("visits must be distinct nonempty IDs")

    if args.binary:
        exe = Path(args.binary).resolve()
        base_cmd = [str(exe)]
    else:
        exe = find_godot(args.godot)
        base_cmd = [str(exe), "--path", str(GAME_DIR)]
    if args.windowed:
        base_cmd += ["--resolution", args.resolution, "--disable-vsync"]
    else:
        base_cmd += ["--headless", "--fixed-fps", "60"]
    base_cmd += ["--", "--run-test", str(PROBE)]

    stamp = dt.datetime.now(dt.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    out_dir = Path(args.out_dir).resolve() if args.out_dir else REMAKE_ROOT / "exports" / "perf" / stamp
    out_dir.mkdir(parents=True, exist_ok=True)

    load_before = os.getloadavg()
    cpus = os.cpu_count() or 1
    runs: list[dict] = []
    max_load = load_before[0]
    with tempfile.TemporaryDirectory(prefix="hp2_remake_perf_") as tmp:
        for i in range(args.runs):
            env = os.environ.copy()
            env["HP2_REMAKE_SAVE_DIR"] = str(Path(tmp) / f"saves_{i}")
            env["HP2_PERF_OUT"] = str(out_dir / f"run_{i + 1}.json")
            env["HP2_PERF_FRAMES"] = str(args.frames)
            env["HP2_PERF_WARMUP"] = str(args.warmup)
            env["HP2_PERF_VISITS"] = args.visits
            print(f"+ run {i + 1}/{args.runs}: {' '.join(base_cmd)}", flush=True)
            runs.append(run_once(base_cmd, REMAKE_ROOT, env, args.timeout))
            max_load = max(max_load, os.getloadavg()[0])

    first = runs[0]
    engine = first["engine"]
    meta = {
        "started_utc": stamp,
        "executable": str(exe),
        "executable_sha256": sha256(exe),
        "engine": f"{engine.get('string', engine.get('major'))}",
        "renderer": f"{first['rendering_method']}/{first['renderer']}",
        "display_server": first["display_server"],
        "video_adapter": first["video_adapter"],
        "headless": first["headless"],
        "host": f"{platform.system()} {platform.machine()} {platform.processor()}",
        "processor_count": first["processor_count"],
        "loadavg_before": f"{load_before[0]:.2f}",
        "loadavg_max": round(max_load, 2),
        "noisy": max_load > cpus,
        "runs": args.runs,
        "sample_frames": args.frames,
        "warmup_frames": args.warmup,
        "static_memory_peak_mib": max(r["static_memory_peak_bytes"] for r in runs) / (1 << 20),
    }
    if args.binary:
        assets = [exe.with_suffix(".pck"), *exe.parent.glob("libremake_gdext.*.so")]
        meta["asset_sha256"] = {path.name: sha256(path) for path in assets if path.is_file()}
    rows = aggregate(runs)
    if not rows:
        raise SystemExit("PERF_FAIL: no measurements")
    (out_dir / "summary.json").write_text(json.dumps({"meta": meta, "visits": rows}, indent=2) + "\n", encoding="utf-8")
    md = render_markdown(meta, rows, args.budget_ms)
    (out_dir / "summary.md").write_text(md, encoding="utf-8")
    print(md)
    print(f"Report: {out_dir / 'summary.md'}")

    failures = [r["visit"] for r in rows if "error" in r or "partial_errors" in r or r.get("runs") != args.runs]
    if args.budget_ms is not None:
        failures += [r["visit"] for r in rows if "error" not in r and r["frame_ms_p95"] > args.budget_ms]
    failures += [r["visit"] for r in rows if r.get("save_all_ok") is False]
    if failures:
        print(f"PERF_FAIL: {', '.join(sorted(set(failures)))}", file=sys.stderr)
        return 1
    print("PERF_PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
