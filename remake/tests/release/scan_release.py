#!/usr/bin/env python3
"""Release content scanner for the independent remake.

Checks the remake source tree, the Rust dependency graph and (optionally) an
exported build for content that must never ship:

* retail game files (Unreal packages, textures, sounds, music, localisation)
* private captures, reference-run artifacts and personal saves
* references to the separate reference implementation under ``original/``
* links against reference crates (by name or by path dependency)
* resources referenced by scenes that are missing from the exported pack
* assets whose review status is not approved (warning in development,
  failure with ``--release``)

The scanner reads only the remake tree and the export directory. It never
needs ``original/`` to exist.

Exit status: 0 = clean, 1 = blocking findings, 2 = usage error.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import struct
import subprocess
import sys
from dataclasses import dataclass, field
from pathlib import Path

REMAKE_ROOT = Path(__file__).resolve().parents[2]
GAME_DIR = REMAKE_ROOT / "game"
RUST_DIR = REMAKE_ROOT / "rust"
SPECS_DIR = REMAKE_ROOT / "specs"

# Directories that are build output or editor caches, never source.
SKIP_DIRS = {".git", ".godot", "target", "exports", "__pycache__", ".import"}

# File extensions used by the 2002 retail release (Unreal Engine 2 era) and
# common retail install artefacts. None of these may appear in the remake.
RETAIL_EXTENSIONS = {
    ".unr",  # maps
    ".utx",  # textures
    ".uax",  # sounds
    ".umx",  # music
    ".usx",  # static meshes
    ".ukx",  # animations
    ".u",  # compiled script packages
    ".int", ".det", ".frt", ".itt", ".est",  # localisation tables
    ".uvx",  # video
    ".bik",  # Bink video
    ".hp2save", ".sav",  # retail / personal saves
    ".iso", ".cue", ".mdf", ".mds", ".nrg",  # disc images
    ".cab", ".hdr",  # installer archives
}

# Private capture / reference-run artefacts.
CAPTURE_PATTERNS = (
    re.compile(r"(^|/)HP2_ARTIFACT", re.IGNORECASE),
    re.compile(r"(^|/)reference[_-]?runs?(/|$)", re.IGNORECASE),
    re.compile(r"(^|/)captures?(/|$)", re.IGNORECASE),
    re.compile(r"(^|/)retail(_root|_media|_install)?(/|$)", re.IGNORECASE),
    re.compile(r"\.(trace|replaycap|rgcap|dmp|core)$", re.IGNORECASE),
    re.compile(r"(^|/)remake_saves(/|$)"),
    re.compile(r"(^|/)Saves?(/|$)"),
)

# Text markers that indicate a dependency on, or a copy from, the reference
# implementation. Matched case-sensitively in text sources.
SOURCE_MARKERS = (
    "original/",
    "../original",
    "hp2_game_rust",
    "hp2-engine",
    "hp2_engine",
    "hp2-core",
    "hp2_core",
    "hp2-script-aot",
    "hp2_script_aot",
    "RetailSmokeInputs",
    "ScriptInputs",
)

# Byte markers scanned inside exported binaries (shared libraries, packs).
BINARY_MARKERS = (
    b"hp2_engine",
    b"hp2_core",
    b"hp2_game_rust",
    b"hp2_script_aot",
    b"hp2_render",
    b"hp2_import",
    b"/original/crates/",
)

TEXT_SUFFIXES = {
    ".gd", ".tscn", ".tres", ".json", ".cfg", ".godot", ".gdextension", ".rs",
    ".toml", ".py", ".sh", ".md", ".txt", ".csv", ".po", ".pot", ".gdshader",
}

# Files allowed to mention reference markers because they document or police
# the separation (this scanner, the test runner and planning documents).
MARKER_ALLOWLIST = {
    "tests/release/scan_release.py",
    "tests/run_tests.py",
    "MASTER_PLAN.md",
    "README.md",
}
MARKER_ALLOWED_DIRS = ("specs/",)

APPROVED_ASSET_STATUSES = {"approved", "final", "shipped"}


@dataclass
class Report:
    errors: list[str] = field(default_factory=list)
    warnings: list[str] = field(default_factory=list)
    info: list[str] = field(default_factory=list)

    def error(self, msg: str) -> None:
        self.errors.append(msg)

    def warn(self, msg: str) -> None:
        self.warnings.append(msg)

    def note(self, msg: str) -> None:
        self.info.append(msg)

    def as_dict(self) -> dict:
        return {"errors": self.errors, "warnings": self.warnings, "info": self.info}


# ---------------------------------------------------------------------------
# Source tree
# ---------------------------------------------------------------------------

def iter_source_files(root: Path):
    for path in sorted(root.rglob("*")):
        rel_parts = path.relative_to(root).parts
        if any(part in SKIP_DIRS for part in rel_parts):
            continue
        if path.is_file():
            yield path


def scan_source_tree(report: Report) -> None:
    count = 0
    for path in iter_source_files(REMAKE_ROOT):
        count += 1
        rel = path.relative_to(REMAKE_ROOT).as_posix()
        suffix = path.suffix.lower()
        if suffix in RETAIL_EXTENSIONS:
            report.error(f"retail-format file in source tree: {rel}")
        for pattern in CAPTURE_PATTERNS:
            if pattern.search(rel):
                report.error(f"capture/save/retail path in source tree: {rel}")
                break
        if suffix in TEXT_SUFFIXES and rel not in MARKER_ALLOWLIST and not rel.startswith(MARKER_ALLOWED_DIRS):
            try:
                text = path.read_text(encoding="utf-8")
            except UnicodeDecodeError:
                report.warn(f"non-UTF-8 text file: {rel}")
                continue
            for marker in SOURCE_MARKERS:
                if marker in text:
                    report.error(f"reference marker {marker!r} in {rel}")
        if path.stat().st_size > 50 * 1024 * 1024 and not rel.startswith("game/bin/"):
            report.warn(f"large file (>50 MiB) in source tree: {rel}")
    report.note(f"source files scanned: {count}")


def scan_rust_dependencies(report: Report) -> None:
    manifests = [RUST_DIR / "Cargo.toml", *sorted((RUST_DIR / "crates").glob("*/Cargo.toml"))]
    path_dep = re.compile(r'path\s*=\s*"([^"]+)"')
    for manifest in manifests:
        if not manifest.exists():
            continue
        for match in path_dep.finditer(manifest.read_text(encoding="utf-8")):
            target = (manifest.parent / match.group(1)).resolve()
            try:
                target.relative_to(RUST_DIR.resolve())
            except ValueError:
                report.error(
                    f"path dependency escapes remake/rust: {manifest.relative_to(REMAKE_ROOT)} -> {match.group(1)}"
                )
    lock = RUST_DIR / "Cargo.lock"
    if lock.exists():
        names = re.findall(r'^name = "([^"]+)"', lock.read_text(encoding="utf-8"), re.MULTILINE)
        bad = sorted({n for n in names if n.startswith("hp2-") or n.startswith("hp2_")})
        for name in bad:
            report.error(f"Cargo.lock contains reference crate {name!r}")
        report.note(f"Cargo.lock packages: {len(set(names))}")
    else:
        report.warn("rust/Cargo.lock missing; dependency graph not pinned")


def scan_asset_ledger(report: Report, release: bool) -> None:
    ledger = SPECS_DIR / "assets.md"
    if not ledger.exists():
        report.error("specs/assets.md missing; asset provenance cannot be checked")
        return
    rows = []
    for line in ledger.read_text(encoding="utf-8").splitlines():
        if not line.startswith("| `"):
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        asset_id = cells[0].strip("`")
        status = cells[-1].strip("`* ").lower()
        rows.append((asset_id, status))
    pending = [(a, s) for a, s in rows if s not in APPROVED_ASSET_STATUSES]
    report.note(f"asset ledger rows: {len(rows)}, approved: {len(rows) - len(pending)}")
    for asset_id, status in pending:
        msg = f"asset {asset_id} is {status!r}, not approved"
        if release:
            report.error(msg)
        else:
            report.warn(msg)


# ---------------------------------------------------------------------------
# Godot pack
# ---------------------------------------------------------------------------

PACK_MAGIC = 0x43504447  # "GDPC"


def read_pack_directory(data: bytes) -> tuple[dict, list[dict]]:
    """Parse a Godot 4 .pck directory (pack formats 2-4)."""
    if len(data) < 0x70:
        raise ValueError("file too small for a Godot pack")
    start = 0
    magic = struct.unpack_from("<I", data, 0)[0]
    if magic != PACK_MAGIC:
        # Embedded pack: trailer at the end of the executable.
        if struct.unpack_from("<I", data, len(data) - 4)[0] != PACK_MAGIC:
            raise ValueError("no Godot pack header found")
        pck_size = struct.unpack_from("<Q", data, len(data) - 12)[0]
        start = len(data) - 12 - pck_size
        magic = struct.unpack_from("<I", data, start)[0]
        if magic != PACK_MAGIC:
            raise ValueError("embedded pack header not found")
    fmt, major, minor, patch = struct.unpack_from("<4I", data, start + 4)
    header = {"format": fmt, "godot": f"{major}.{minor}.{patch}"}
    if fmt < 2:
        raise ValueError(f"unsupported pack format {fmt}")
    flags, file_base = struct.unpack_from("<IQ", data, start + 20)
    header["flags"] = flags
    if flags & 1:
        raise ValueError("pack directory is encrypted; scan the unencrypted build instead")
    rel_base = bool(flags & 2)
    if fmt >= 3:
        dir_offset = struct.unpack_from("<Q", data, start + 32)[0]
        cursor = start + dir_offset
    else:
        cursor = start + 32 + 16 * 4
    abs_base = start + file_base if rel_base or fmt >= 3 else file_base
    (count,) = struct.unpack_from("<I", data, cursor)
    cursor += 4
    entries = []
    for _ in range(count):
        (plen,) = struct.unpack_from("<I", data, cursor)
        cursor += 4
        raw = data[cursor:cursor + plen]
        cursor += plen
        path = raw.rstrip(b"\x00").decode("utf-8", errors="replace")
        offset, size = struct.unpack_from("<QQ", data, cursor)
        cursor += 16
        md5 = data[cursor:cursor + 16].hex()
        cursor += 16
        (eflags,) = struct.unpack_from("<I", data, cursor)
        cursor += 4
        if not path.startswith("res://") and not path.startswith("user://"):
            path = "res://" + path
        entries.append({"path": path, "offset": abs_base + offset, "size": size, "md5": md5, "flags": eflags})
    header["file_count"] = count
    return header, entries


def expected_pack_paths() -> set[str]:
    """Source resources that an all_resources export must contain."""
    wanted = set()
    for path in iter_source_files(GAME_DIR):
        rel = path.relative_to(GAME_DIR).as_posix()
        if rel.startswith("bin/") or path.suffix in (".uid", ".import") or rel == "export_presets.cfg":
            continue
        if path.suffix in (".gd", ".tscn", ".tres", ".json", ".gdshader", ".gdextension"):
            wanted.add("res://" + rel)
    return wanted


def scan_pack(report: Report, pack_path: Path) -> None:
    data = pack_path.read_bytes()
    try:
        header, entries = read_pack_directory(data)
    except ValueError as exc:
        report.error(f"{pack_path.name}: {exc}")
        return
    report.note(
        f"{pack_path.name}: Godot {header['godot']} pack format {header['format']}, {header['file_count']} entries, "
        f"sha256 {hashlib.sha256(data).hexdigest()[:16]}"
    )
    present = set()
    for entry in entries:
        path = entry["path"]
        present.add(path)
        rel = path.removeprefix("res://")
        suffix = Path(rel).suffix.lower()
        if path.startswith("user://"):
            report.error(f"pack contains user data: {path}")
        if suffix in RETAIL_EXTENSIONS:
            report.error(f"pack contains retail-format file: {path}")
        for pattern in CAPTURE_PATTERNS:
            if pattern.search(rel):
                report.error(f"pack contains capture/save path: {path}")
                break
        if rel.startswith(("tests/", "art_source/", "specs/", "rust/")):
            report.error(f"pack contains non-game tree: {path}")
        if entry["offset"] + entry["size"] > len(data):
            report.error(f"pack entry extends past end of file: {path}")
    # Text-format payloads (json, cfg, plain resources) can be scanned directly.
    for entry in entries:
        payload = data[entry["offset"]:entry["offset"] + entry["size"]]
        for marker in BINARY_MARKERS:
            if marker in payload:
                report.error(f"pack entry {entry['path']} contains reference marker {marker.decode()!r}")
    missing = []
    for want in sorted(expected_pack_paths()):
        if want in present or f"{want}.remap" in present:
            continue
        # Exported scripts may be stored as tokenised .gdc with a remap.
        if want.endswith(".gd") and (want[:-3] + ".gdc") in present:
            continue
        missing.append(want)
    for want in missing:
        report.error(f"resource missing from export: {want}")
    # Every remap target must also be present.
    for entry in entries:
        if entry["path"].endswith(".remap"):
            payload = data[entry["offset"]:entry["offset"] + entry["size"]].decode("utf-8", errors="replace")
            m = re.search(r'path="([^"]+)"', payload)
            if m and m.group(1) not in present:
                report.error(f"remap {entry['path']} points at missing {m.group(1)}")


def scan_binary(report: Report, path: Path) -> None:
    data = path.read_bytes()
    hits = [m.decode() for m in BINARY_MARKERS if m in data]
    for marker in hits:
        report.error(f"{path.name} contains reference marker {marker!r}")
    report.note(f"{path.name}: {len(data)} bytes, sha256 {hashlib.sha256(data).hexdigest()[:16]}")


def scan_export_dir(report: Report, export_dir: Path) -> None:
    if not export_dir.is_dir():
        report.error(f"export directory not found: {export_dir}")
        return
    packs = sorted(export_dir.glob("*.pck"))
    libs = sorted([*export_dir.glob("*.so"), *export_dir.glob("*.dll"), *export_dir.glob("*.dylib")])
    if not packs:
        # Embedded pack: try each executable-looking file.
        for candidate in sorted(export_dir.iterdir()):
            if candidate.is_file() and candidate.suffix not in (".so", ".dll", ".dylib", ".sh", ".txt"):
                try:
                    read_pack_directory(candidate.read_bytes())
                except (ValueError, struct.error):
                    continue
                packs.append(candidate)
    if not packs:
        report.error(f"no Godot pack found in {export_dir}")
    for pack in packs:
        scan_pack(report, pack)
    if not libs:
        report.warn(f"no GDExtension library next to the export in {export_dir}")
    for lib in libs:
        scan_binary(report, lib)
    for path in sorted(export_dir.rglob("*")):
        if not path.is_file():
            continue
        rel = path.relative_to(export_dir).as_posix()
        if path.suffix.lower() in RETAIL_EXTENSIONS:
            report.error(f"export dir contains retail-format file: {rel}")
        for pattern in CAPTURE_PATTERNS:
            if pattern.search(rel):
                report.error(f"export dir contains capture/save path: {rel}")
                break


def git_tracked_leaks(report: Report) -> None:
    """Ensure build outputs and private data are not tracked or staged."""
    try:
        out = subprocess.run(
            ["git", "ls-files", "--cached", "--others", "--exclude-standard", "--", "."],
            cwd=REMAKE_ROOT, text=True, capture_output=True, check=True,
        ).stdout.splitlines()
    except (OSError, subprocess.CalledProcessError):
        report.warn("git unavailable; skipped tracked-file check")
        return
    for rel in out:
        if rel.startswith(("exports/", "rust/target/")) or "/.godot/" in f"/{rel}":
            report.error(f"build output not ignored by git: {rel}")
        if rel.endswith((".so", ".dll", ".dylib")):
            report.error(f"binary library not ignored by git: {rel}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--export-dir", action="append", default=[], help="Exported build directory to scan (repeatable)")
    parser.add_argument("--release", action="store_true", help="Treat unapproved assets as blocking")
    parser.add_argument("--json", metavar="PATH", help="Write the report as JSON")
    parser.add_argument("--quiet", action="store_true", help="Only print findings and the verdict")
    args = parser.parse_args()

    report = Report()
    scan_source_tree(report)
    scan_rust_dependencies(report)
    git_tracked_leaks(report)
    scan_asset_ledger(report, args.release)
    for export_dir in args.export_dir:
        scan_export_dir(report, Path(export_dir).resolve())

    if not args.quiet:
        for line in report.info:
            print(f"INFO: {line}")
    for line in report.warnings:
        print(f"WARN: {line}")
    for line in report.errors:
        print(f"RELEASE_SCAN_FAIL: {line}", file=sys.stderr)
    if args.json:
        Path(args.json).write_text(json.dumps(report.as_dict(), indent=2) + "\n", encoding="utf-8")
    verdict = "FAIL" if report.errors else "PASS"
    mode = "release" if args.release else "development"
    print(f"RELEASE_SCAN_{verdict}: {len(report.errors)} errors, {len(report.warnings)} warnings ({mode} mode)")
    return 1 if report.errors else 0


if __name__ == "__main__":
    sys.exit(main())
