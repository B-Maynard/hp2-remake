#!/usr/bin/env python3
"""Localization and subtitle readiness checks for the remake.

Checks performed (all read-only on the game tree):

1. **Locale parity.** Every ``game/content/dialogue_<locale>.json`` has the
   same sequence keys, beat counts and speakers as the English source table.
2. **Subtitle readability.** Each beat is shown long enough to read. The
   default limit is 17 characters per second with a 1.2 s minimum on screen
   (common broadcast/game subtitle guidance). Over-limit beats are warnings
   by default and errors with ``--strict``.
3. **Line length.** Flag cues over twice the target line length for layout review.
4. **Hard-coded UI strings.** GDScript lines that assign literal text to
   Control properties are listed so they can be moved into a string table
   before translation. These are warnings by default and errors with ``--strict``.
5. **Pseudo-locale.** ``--pseudo OUT`` writes an accented, ~40% expanded copy
   of the English table for layout and font-fallback testing.

Exit status: 0 = no errors, 1 = errors.
"""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
import re
import sys

REMAKE_ROOT = Path(__file__).resolve().parents[2]
GAME_DIR = REMAKE_ROOT / "game"
CONTENT_DIR = GAME_DIR / "content"
SOURCE_LOCALE = "en"

UI_ASSIGN = re.compile(r'\.(text|tooltip_text|placeholder_text|title)\s*=\s*"([^"]*[A-Za-z][^"]*)"')
UI_CALL = re.compile(r'\b(_make_button|show_cast_feedback|add_item|set_item_text|add_tab|set_tab_title)\(\s*"([^"]*[A-Za-z][^"]*)"')

PSEUDO_MAP = str.maketrans({
    "a": "á", "e": "é", "i": "í", "o": "ö", "u": "ü", "c": "ç", "n": "ñ", "y": "ý",
    "A": "Å", "E": "É", "I": "Î", "O": "Ø", "U": "Û", "C": "Ç", "N": "Ñ", "Y": "Ý",
})


FORMAT = re.compile(r"%[-+0-9.]*[sdfx%]|%")
LOOKUP = re.compile(r'SessionManager\.(ui|get_dialogue_beats)\("([^"]+)"\)')


def load_tables(kind: str, errors: list[str]) -> dict[str, dict]:
    tables = {}
    for path in sorted(CONTENT_DIR.glob(f"{kind}_*.json")):
        locale = path.stem.removeprefix(kind + "_")
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except ValueError as exc:
            errors.append(f"{path.name} invalid JSON {exc}")
            continue
        if not isinstance(data, dict) or not data:
            errors.append(f"{path.name} expected a nonempty object")
            continue
        tables[locale] = {}
        for key, value in data.items():
            if kind == "ui":
                valid = isinstance(value, str) and value.strip()
            else:
                valid = isinstance(value, list) and value and all(
                    isinstance(b, dict) and isinstance(b.get("speaker"), str)
                    and ("speaker_name" not in b or (isinstance(b["speaker_name"], str) and b["speaker_name"].strip()))
                    and isinstance(b.get("text"), str) and b["text"].strip()
                    and type(b.get("duration")) in (float, int)
                    and 0 < b["duration"] < math.inf for b in value
                )
            if valid:
                tables[locale][key] = value
            else:
                errors.append(f"{path.name} invalid {kind} entry {key!r}")
    return tables


def check_ui(tables: dict, dialogue: dict, errors: list[str]) -> None:
    source = tables.get(SOURCE_LOCALE, {})
    if not source:
        errors.append("missing English UI table")
    for locale in sorted(set(tables) | set(dialogue)):
        table = tables.get(locale, {})
        if locale not in dialogue:
            errors.append(f"[{locale}] missing dialogue table")
        for key in sorted(source.keys() ^ table.keys()):
            errors.append(f"[{locale}] {'extra' if key in table else 'missing'} UI key {key}")
        for key in sorted(source.keys() & table.keys()):
            if FORMAT.findall(source[key]) != FORMAT.findall(table[key]):
                errors.append(f"[{locale}] format placeholders differ for {key}")
    visits_path = GAME_DIR / "content/visits.json"
    if visits_path.exists():
        for visit in json.loads(visits_path.read_text(encoding="utf-8"))["visits"]:
            if "visit." + visit not in source:
                errors.append(f"Missing visit title for {visit}")
    catalogs = {"ui": source, "get_dialogue_beats": dialogue.get(SOURCE_LOCALE, {})}
    for path in sorted(GAME_DIR.rglob("*.gd")):
        for method, key in LOOKUP.findall(path.read_text(encoding="utf-8")):
            if key not in catalogs[method]:
                errors.append(f"{path.name} unknown {method} key {key}")


def check_parity(tables: dict[str, dict], errors: list[str], notes: list[str]) -> None:
    source = tables.get(SOURCE_LOCALE)
    if source is None:
        errors.append(f"missing source table content/dialogue_{SOURCE_LOCALE}.json")
        return
    notes.append(f"locales present: {', '.join(sorted(tables))}")
    for locale, table in sorted(tables.items()):
        if locale == SOURCE_LOCALE:
            continue
        for key in sorted(set(source) - set(table)):
            errors.append(f"[{locale}] missing sequence {key!r}")
        for key in sorted(set(table) - set(source)):
            errors.append(f"[{locale}] extra sequence {key!r} not in source")
        for key in sorted(set(source) & set(table)):
            src_beats, loc_beats = source[key], table[key]
            if len(src_beats) != len(loc_beats):
                errors.append(f"[{locale}] {key}: {len(loc_beats)} beats, source has {len(src_beats)}")
                continue
            for i, (a, b) in enumerate(zip(src_beats, loc_beats)):
                if a.get("speaker") != b.get("speaker"):
                    errors.append(f"[{locale}] {key}[{i}]: speaker {b.get('speaker')!r} != {a.get('speaker')!r}")
                if sorted(re.findall(r"\{[^}]+\}", a["text"])) != sorted(re.findall(r"\{[^}]+\}", b["text"])):
                    errors.append(f"[{locale}] {key}[{i}] dialogue placeholders differ")
                if not str(b.get("text", "")).strip():
                    errors.append(f"[{locale}] {key}[{i}]: empty text")


def check_readability(tables: dict[str, dict], cps: float, min_secs: float, max_line: int,
                      strict: bool, errors: list[str], warnings: list[str]) -> list[dict]:
    findings = []
    for locale, table in sorted(tables.items()):
        for key, beats in sorted(table.items()):
            if not isinstance(beats, list):
                errors.append(f"[{locale}] {key}: expected a list of beats")
                continue
            for i, beat in enumerate(beats):
                text = str(beat.get("text", ""))
                speaker = str(beat.get("speaker_name", beat.get("speaker", "")))
                shown = f"{speaker}: {text}" if speaker else text
                duration = float(beat.get("duration", 0.0))
                needed = max(min_secs, len(shown) / cps)
                if duration + 1e-6 < needed:
                    msg = (f"[{locale}] {key}[{i}] needs {needed:.1f}s at {cps:g} cps, shown {duration:.1f}s "
                           f"({len(shown)} chars, {len(shown) / max(duration, 0.01):.0f} cps)")
                    (errors if strict else warnings).append(msg)
                    findings.append({"locale": locale, "key": key, "beat": i, "chars": len(shown),
                                     "duration": duration, "recommended": round(needed, 1)})
                if len(shown) > 2 * max_line:
                    msg = f"[{locale}] {key}[{i}] is {len(shown)} chars; exceeds two {max_line}-char subtitle lines"
                    (errors if strict else warnings).append(msg)
    return findings


def inventory_ui_strings() -> list[tuple[str, int, str]]:
    found = []
    for path in sorted(GAME_DIR.rglob("*.gd")):
        if ".godot" in path.parts:
            continue
        for lineno, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if line.lstrip().startswith("#"):
                continue
            for pattern in (UI_ASSIGN, UI_CALL):
                for m in pattern.finditer(line):
                    literal = m.group(2)
                    if len(literal.strip(" []+%sd|·:.0123456789")) < 2:
                        continue  # format scaffolding such as "[ %s ]" or "+"
                    found.append((path.relative_to(REMAKE_ROOT).as_posix(), lineno, literal))
    return found


def pseudo_text(text: str) -> str:
    out, i = [], 0
    for m in re.finditer(r"%[-+0-9.]*[sdfx%]|\{[^}]*\}", text):
        out.append(text[i:m.start()].translate(PSEUDO_MAP))
        out.append(m.group(0))  # keep format placeholders intact
        i = m.end()
    out.append(text[i:].translate(PSEUDO_MAP))
    body = "".join(out)
    pad = "~" * max(2, int(len(text) * 0.4))
    return f"[{body} {pad}]"


def write_pseudo(source: dict, out: Path) -> None:
    pseudo = {
        key: [{**beat, "text": pseudo_text(str(beat.get("text", ""))),
               "duration": round(float(beat.get("duration", 2.5)) * 1.4, 2)} for beat in beats]
        for key, beats in source.items()
    }
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(pseudo, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--cps", type=float, default=17.0, help="Maximum reading speed, characters per second")
    parser.add_argument("--min-seconds", type=float, default=1.2)
    parser.add_argument("--max-line-chars", type=int, default=42)
    parser.add_argument("--strict", action="store_true", help="Readability and hard-coded strings become errors")
    parser.add_argument("--pseudo", metavar="OUT", help="Write a pseudo-locale table to OUT")
    parser.add_argument("--json", metavar="PATH", help="Write findings as JSON")
    args = parser.parse_args()

    errors: list[str] = []
    warnings: list[str] = []
    notes: list[str] = []
    if not (0 < args.cps < math.inf and 0 < args.min_seconds < math.inf and args.max_line_chars > 0):
        parser.error("reading limits must be positive and finite")
    tables = load_tables("dialogue", errors)
    ui_tables = load_tables("ui", errors)
    check_ui(ui_tables, tables, errors)
    notes.append(f"English UI keys: {len(ui_tables.get(SOURCE_LOCALE, {}))}")
    check_parity(tables, errors, notes)
    slow = check_readability(tables, args.cps, args.min_seconds, args.max_line_chars, args.strict, errors, warnings)
    ui = inventory_ui_strings()
    for rel, lineno, literal in ui:
        msg = f"hard-coded UI string {rel}:{lineno}: {literal!r}"
        (errors if args.strict else warnings).append(msg)
    beat_total = sum(len(v) for v in tables.get(SOURCE_LOCALE, {}).values())
    notes.append(f"source beats: {beat_total}; beats exceeding reading speed: {len(slow)}; hard-coded UI strings: {len(ui)}")

    if args.pseudo and SOURCE_LOCALE in tables:
        write_pseudo(tables[SOURCE_LOCALE], Path(args.pseudo))
        notes.append(f"pseudo-locale written to {args.pseudo}")
    if args.json:
        Path(args.json).write_text(json.dumps({
            "errors": errors, "warnings": warnings, "notes": notes, "slow_beats": slow,
            "ui_strings": [{"file": r, "line": n, "text": t} for r, n, t in ui],
        }, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    for line in notes:
        print(f"INFO: {line}")
    for line in warnings:
        print(f"WARN: {line}")
    for line in errors:
        print(f"L10N_FAIL: {line}", file=sys.stderr)
    print(f"L10N_{'FAIL' if errors else 'PASS'}: {len(errors)} errors, {len(warnings)} warnings")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
