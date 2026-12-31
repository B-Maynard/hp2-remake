#!/usr/bin/env python3
"""Master verification runner for the independent Chamber of Secrets Godot 4.8 + Rust remake."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile


REMAKE_ROOT = Path(__file__).resolve().parent.parent
GAME_DIR = REMAKE_ROOT / "game"
RUST_DIR = REMAKE_ROOT / "rust"
TESTS_DIR = REMAKE_ROOT / "tests"
DEFAULT_GODOT = Path("/home/ubuntu/.cache/godot-4.8/Godot_v4.8-stable_linux.arm64")


def find_godot(explicit: str | None) -> Path:
    if explicit:
        return Path(explicit).resolve()
    env_bin = os.environ.get("GODOT4_BIN")
    if env_bin:
        return Path(env_bin).resolve()
    for candidate in (DEFAULT_GODOT, shutil.which("godot4"), shutil.which("godot")):
        if candidate and Path(candidate).is_file():
            return Path(candidate).resolve()
    raise FileNotFoundError("Godot 4.8 binary not found; set GODOT4_BIN or pass --godot")


def run_cmd(cmd: list[str], cwd: Path, env: dict[str, str] | None = None, timeout: int = 120) -> subprocess.CompletedProcess[str]:
    print(f"+ {' '.join(cmd)}")
    proc = subprocess.run(
        cmd,
        cwd=str(cwd),
        env=env,
        text=True,
        capture_output=True,
        timeout=timeout,
    )
    if proc.stdout:
        print(proc.stdout.rstrip())
    if proc.stderr:
        print(proc.stderr.rstrip(), file=sys.stderr)
    return proc


def check_static_integrity() -> None:
    print("\n=== 1. Static integrity, broken references, duplicate IDs, isolation ===")
    res_pattern = re.compile(r'res://([A-Za-z0-9_./-]+)')
    stable_id_pattern = re.compile(r'stable_id\s*=\s*"([^"]+)"')
    forbidden_refs = ("original/", "../original", "hp2_game_rust", "hp2-core", "hp2-engine")

    broken: list[str] = []
    duplicates: list[str] = []
    leaks: list[str] = []

    for path in sorted(GAME_DIR.rglob("*")):
        if not path.is_file() or path.suffix not in (".gd", ".tscn", ".json", ".cfg", ".godot"):
            continue
        text = path.read_text(encoding="utf-8")
        for needle in forbidden_refs:
            if needle in text:
                leaks.append(f"{path.relative_to(REMAKE_ROOT)} references {needle!r}")
        for match in res_pattern.finditer(text):
            rel = match.group(1)
            if rel.startswith("bin/"):
                continue
            target = GAME_DIR / rel
            if not target.exists():
                broken.append(f"{path.relative_to(REMAKE_ROOT)} -> res://{rel}")
        if path.suffix == ".tscn":
            seen: set[str] = set()
            for sid in stable_id_pattern.findall(text):
                if sid in seen:
                    duplicates.append(f"{path.relative_to(REMAKE_ROOT)} duplicate stable_id={sid!r}")
                seen.add(sid)

    for path in sorted((RUST_DIR / "crates").rglob("*.rs")):
        text = path.read_text(encoding="utf-8")
        for needle in forbidden_refs:
            if needle in text:
                leaks.append(f"{path.relative_to(REMAKE_ROOT)} references {needle!r}")

    if broken or duplicates or leaks:
        for item in broken + duplicates + leaks:
            print(f"STATIC_FAIL: {item}", file=sys.stderr)
        raise SystemExit(1)
    print("STATIC_PASS: zero broken res:// paths, zero duplicate stable_ids, zero references to original/")


def run_rust_tests() -> None:
    print("\n=== 2. Independent Rust core tests ===")
    env = os.environ.copy()
    env["PATH"] = f"{Path.home() / '.cargo' / 'bin'}:{env.get('PATH', '')}"
    proc = run_cmd(["cargo", "test", "-p", "remake-core"], cwd=RUST_DIR, env=env)
    if proc.returncode != 0:
        raise SystemExit(proc.returncode)


def run_godot_test(godot: Path, script_path: Path, save_dir: Path, label: str,
                   *, exported: bool = False, extra_args: tuple[str, ...] = ()) -> None:
    print(f"\n=== Godot test: {label} ===")
    env = os.environ.copy()
    env["HP2_REMAKE_SAVE_DIR"] = str(save_dir)
    # Keep baseline and fallback checks independent of any personal audio library.
    env["HP2_REMAKE_AUDIO_DIR"] = ""
    env["HP2_REMAKE_OPENING_DIR"] = ""
    proc = run_cmd(
        [
            str(godot),
            "--language", "en",
            "--headless",
            *([] if exported else ["--path", str(GAME_DIR)]),
            "--",
            "--run-test",
            str(script_path),
            *extra_args,
        ],
        cwd=save_dir.parent if exported else REMAKE_ROOT,
        env=env,
        timeout=90,
    )
    if proc.returncode != 0 or "TEST_PASS:" not in proc.stdout or "ERROR:" in proc.stderr:
        print(f"GODOT_TEST_FAIL: {label} (exit={proc.returncode})", file=sys.stderr)
        raise SystemExit(proc.returncode or 1)


def check_language_restart(binary: Path, saves: Path, *, exported: bool = False) -> None:
    run_godot_test(binary, TESTS_DIR / "test_save_diagnostics.gd", saves.with_name(saves.name + "_diagnostics"),
                   "Save diagnostics", exported=exported)
    run_godot_test(binary, TESTS_DIR / "test_language.gd", saves, "French options", exported=exported)
    run_godot_test(binary, TESTS_DIR / "test_subtitles.gd", saves, "French after restart",
                   exported=exported, extra_args=("--expect-french",))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", default=None, help="Path to Godot 4.8 binary")
    parser.add_argument("--export-bin", default=None, help="Optional exported standalone binary to smoke-test")
    args = parser.parse_args()

    godot = find_godot(args.godot)
    print(f"Using Godot binary: {godot}")

    check_static_integrity()
    subprocess.run([sys.executable, str(TESTS_DIR / "release/check_localization.py"), "--strict"], check=True)
    subprocess.run([sys.executable, "-m", "unittest", "discover", "-s", str(TESTS_DIR / "release")], check=True)
    run_rust_tests()

    with tempfile.TemporaryDirectory(prefix="hp2_remake_test_") as tmp:
        tmp_path = Path(tmp)
        run_godot_test(godot, TESTS_DIR / "test_gdext_contract.gd", tmp_path / "gdext", "GDExtension Contract (M1)")
        run_godot_test(godot, TESTS_DIR / "test_player_model.gd", tmp_path / "model", "Harry model and wand")
        run_godot_test(godot, TESTS_DIR / "test_cloister.gd", tmp_path / "cloister", "Entry Hall architecture")
        run_godot_test(godot, TESTS_DIR / "test_flipendo_room.gd", tmp_path / "room", "Flipendo Test Room (M1)")
        run_godot_test(godot, TESTS_DIR / "test_subtitles.gd", tmp_path / "subs", "Opening subtitles")

        check_language_restart(godot, tmp_path / "french")

        # Shared isolated save directory across TWO separate processes for Save -> Quit -> Restart -> Reload.
        campaign_save_dir = tmp_path / "campaign_saves"
        run_godot_test(godot, TESTS_DIR / "test_opening_slice_save.gd", campaign_save_dir, "Opening Slice Save (M2 Phase 1)")
        run_godot_test(godot, TESTS_DIR / "test_opening_slice_reload.gd", campaign_save_dir, "Opening Slice Reload after Restart (M2 Phase 2)")
        run_godot_test(godot, TESTS_DIR / "test_adv1_willow_full.gd", tmp_path / "willow_full", "Adv1Willow 1-to-1 Full Level Walkthrough")
        run_godot_test(godot, TESTS_DIR / "test_storm_scenery.gd", tmp_path / "storm", "Opening scenery and rescue")

        # M3 Repeatable Production integration test (Boss, Hub, Lesson, Challenge, Duel, Quidditch, persistence).
        run_godot_test(godot, TESTS_DIR / "test_m3_production_loop.gd", tmp_path / "m3_saves", "M3 Repeatable Production Loop")

        # M4 Full Campaign & Completionist integration test.
        run_godot_test(godot, TESTS_DIR / "test_m4_full_campaign.gd", tmp_path / "m4_saves", "M4 Full Campaign & Completionist")

        if args.export_bin:
            export_path = Path(args.export_bin).resolve()
            for label, script_name in (
                ("Exported GDExtension Contract", "test_gdext_contract.gd"),
                ("Exported player model", "test_player_model.gd"),
                ("Exported Entry Hall architecture", "test_cloister.gd"),
                ("Exported Flipendo Test Room", "test_flipendo_room.gd"),
                ("Exported subtitles", "test_subtitles.gd"),
                ("Exported M3 Production Loop", "test_m3_production_loop.gd"),
                ("Exported M4 Full Campaign", "test_m4_full_campaign.gd"),
            ):
                run_godot_test(export_path, TESTS_DIR / script_name, tmp_path / f"export_{script_name}",
                               label, exported=True)
            check_language_restart(export_path, tmp_path / "export_french", exported=True)

    print("\nALL REMAKE VERIFICATION CHECKS PASSED.")


if __name__ == "__main__":
    main()
