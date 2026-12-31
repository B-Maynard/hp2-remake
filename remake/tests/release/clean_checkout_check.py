#!/usr/bin/env python3
"""Clean-checkout standalone build check for the independent remake.

Copies only the remake tree (tracked plus untracked-but-not-ignored files) into
an empty temporary directory that has no reference project sibling and no parent
repository, then:

1. builds the Rust GDExtension from source,
2. imports and exports the Godot project with the stock export template,
3. runs the remake test suite against the copy and the exported binary,
4. scans the export with ``tests/release/scan_release.py``.

It records the executable identities (Godot, rustc, cargo) and SHA-256 of
every exported file in a JSON report so each run can be traced.

Usage:
  python3 remake/tests/release/clean_checkout_check.py [--preset "Linux arm64"]
      [--release] [--seed-target] [--keep] [--report PATH]
"""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import tempfile
import time

REMAKE_ROOT = Path(__file__).resolve().parents[2]
REPO_ROOT = REMAKE_ROOT.parent
DEFAULT_GODOT = Path.home() / ".cache/godot-4.8/Godot_v4.8-stable_linux.arm64"


class StepFailed(RuntimeError):
    pass


def log(msg: str) -> None:
    print(msg, flush=True)


def run(cmd: list[str], cwd: Path, env: dict[str, str], timeout: int, label: str, steps: list[dict]) -> str:
    log(f"\n=== {label} ===\n+ {' '.join(cmd)}")
    started = time.monotonic()
    proc = subprocess.run(cmd, cwd=str(cwd), env=env, text=True, capture_output=True, timeout=timeout)
    elapsed = round(time.monotonic() - started, 2)
    output = (proc.stdout + proc.stderr).strip().splitlines()
    tail = output if proc.returncode else output[-25:]
    for line in tail:
        log(f"  {line}")
    steps.append({"label": label, "cmd": cmd, "exit": proc.returncode, "seconds": elapsed})
    if proc.returncode != 0:
        raise StepFailed(f"{label} failed with exit {proc.returncode}")
    return proc.stdout


def find_godot(explicit: str | None) -> Path:
    for candidate in (explicit, os.environ.get("GODOT4_BIN"), str(DEFAULT_GODOT), shutil.which("godot4"), shutil.which("godot")):
        if candidate and Path(candidate).is_file():
            return Path(candidate).resolve()
    raise SystemExit("Godot 4.8 binary not found; pass --godot or set GODOT4_BIN")


def remake_file_list() -> list[str]:
    out = subprocess.run(
        ["git", "ls-files", "--cached", "--others", "--exclude-standard", "-z", "--", "."],
        cwd=REMAKE_ROOT, capture_output=True, check=True,
    ).stdout.decode("utf-8")
    return sorted(p for p in out.split("\0") if p)


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def tool_version(cmd: list[str], env: dict[str, str]) -> str:
    try:
        return subprocess.run(cmd, env=env, capture_output=True, text=True, timeout=60).stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        return "unavailable"


def copy_tree(files: list[str], dest: Path) -> int:
    copied = 0
    for rel in files:
        src = REMAKE_ROOT / rel
        if not src.exists():
            continue  # deleted in the working tree but still in the index
        if src.is_symlink():
            target = src.resolve()
            try:
                target.relative_to(REMAKE_ROOT.resolve())
            except ValueError:
                raise StepFailed(f"symlink escapes remake tree: {rel} -> {target}")
        dst = dest / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src, dst)
        copied += 1
    return copied


def assert_isolated(clean_root: Path) -> None:
    """The copy must not see the reference project or refer back to the source checkout."""
    for probe in (clean_root.parent / "original", clean_root / "original", clean_root.parent / ".git"):
        if probe.exists():
            raise StepFailed(f"isolation breach: {probe} exists")
    needle = str(REPO_ROOT).encode()
    for path in clean_root.rglob("*"):
        if path.is_file() and path.suffix in (".gd", ".tscn", ".json", ".cfg", ".godot", ".toml", ".rs", ".gdextension", ".sh"):
            if needle in path.read_bytes():
                raise StepFailed(f"{path.relative_to(clean_root)} embeds the source checkout path {REPO_ROOT}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", default=None)
    parser.add_argument("--preset", default="Linux arm64", help="Export preset name in game/export_presets.cfg")
    parser.add_argument("--release", action="store_true", help="Build release library and use --export-release")
    parser.add_argument("--seed-target", action="store_true",
                        help="Copy rust/target into the clean tree to reuse compiled third-party crates")
    parser.add_argument("--keep", action="store_true", help="Keep the temporary clean tree for inspection")
    parser.add_argument("--report", default=None, help="Write the JSON run report here")
    parser.add_argument("--skip-tests", action="store_true", help="Build and export only")
    args = parser.parse_args()

    godot = find_godot(args.godot)
    mode = "release" if args.release else "debug"
    env = os.environ.copy()
    env["PATH"] = f"{Path.home() / '.cargo' / 'bin'}:{env.get('PATH', '')}"
    env.pop("CARGO_TARGET_DIR", None)
    env["GODOT4_BIN"] = str(godot)
    env["PYTHONUNBUFFERED"] = "1"

    steps: list[dict] = []
    report: dict = {
        "started_utc": dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds"),
        "host": {"system": platform.system(), "machine": platform.machine(), "release": platform.release()},
        "godot": {"path": str(godot), "sha256": sha256(godot), "version": tool_version([str(godot), "--version"], env)},
        "rustc": tool_version(["rustc", "-V"], env),
        "cargo": tool_version(["cargo", "-V"], env),
        "preset": args.preset,
        "mode": mode,
        "steps": steps,
    }

    tmp = Path(tempfile.mkdtemp(prefix="hp2_remake_clean_"))
    clean_root = tmp / "remake"
    verdict = "FAIL"
    try:
        env["XDG_CONFIG_HOME"] = str(tmp / "config")
        env["HP2_REMAKE_SAVE_DIR"] = str(tmp / "saves")
        files = remake_file_list()
        report["source_files"] = copy_tree(files, clean_root)
        report["source_manifest_sha256"] = hashlib.sha256(
            "\n".join(f"{sha256(clean_root / f)}  {f}" for f in files if (clean_root / f).exists()).encode()
        ).hexdigest()
        if (clean_root / "game/bin").exists():
            shutil.rmtree(clean_root / "game/bin")  # libraries must be rebuilt from source
        assert_isolated(clean_root)
        log(f"Clean tree: {clean_root} ({report['source_files']} files, no reference project or Git metadata)")

        if args.seed_target and (REMAKE_ROOT / "rust/target").is_dir():
            log("Seeding rust/target from the working checkout (third-party crates only are reused)")
            shutil.copytree(
                REMAKE_ROOT / "rust/target", clean_root / "rust/target", symlinks=True,
                ignore=shutil.ignore_patterns("*remake*", "incremental"),
            )

        run(["bash", "build_gdext.sh", mode], clean_root, env, 3600, f"Build GDExtension ({mode})", steps)
        if mode == "release":
            # The editor process used for import/export loads the debug library.
            run(["bash", "build_gdext.sh", "debug"], clean_root, env, 3600, "Build GDExtension (debug, editor)", steps)

        run([str(godot), "--headless", "--path", "game", "--import"], clean_root, env, 600, "Godot import", steps)

        export_dir = clean_root / "exports" / args.preset.lower().replace(" ", "-")
        export_dir.mkdir(parents=True, exist_ok=True)
        binary = export_dir / "hp2_remake_clean"
        flag = "--export-release" if args.release else "--export-debug"
        run([str(godot), "--headless", "--path", "game", flag, args.preset, str(binary)], clean_root, env, 900,
            f"Godot export ({args.preset}, {mode})", steps)
        if not binary.exists():
            candidates = [p for p in export_dir.iterdir() if p.is_file() and os.access(p, os.X_OK) and p.suffix != ".sh"]
            if not candidates:
                raise StepFailed("export produced no executable")
            binary = candidates[0]
        report["export"] = {
            p.name: {"bytes": p.stat().st_size, "sha256": sha256(p)} for p in sorted(export_dir.iterdir()) if p.is_file()
        }

        if not args.skip_tests:
            run([sys.executable, "tests/run_tests.py", "--godot", str(godot), "--export-bin", str(binary)],
                clean_root, env, 3600, "Remake test suite against clean tree and exported binary", steps)

        scan_cmd = [sys.executable, "tests/release/scan_release.py", "--export-dir", str(export_dir), "--quiet"]
        run(scan_cmd, clean_root, env, 600, "Release content scan", steps)
        verdict = "PASS"
    except (StepFailed, subprocess.TimeoutExpired) as exc:
        report["failure"] = str(exc)
        log(f"\nCLEAN_CHECKOUT_FAIL: {exc}")
    finally:
        report["finished_utc"] = dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds")
        report["verdict"] = verdict
        report_path = Path(args.report) if args.report else REMAKE_ROOT / "exports" / "clean-check" / f"clean_check_{mode}.json"
        report_path.parent.mkdir(parents=True, exist_ok=True)
        report_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
        log(f"Report: {report_path}")
        if args.keep:
            log(f"Kept clean tree: {tmp}")
        else:
            shutil.rmtree(tmp, ignore_errors=True)

    log(f"CLEAN_CHECKOUT_{verdict}")
    return 0 if verdict == "PASS" else 1


if __name__ == "__main__":
    sys.exit(main())
