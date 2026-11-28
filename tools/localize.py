#!/usr/bin/env python3
"""Generate TODO locale stub files for Foilbound.

Reads locales/en.lua, extracts `key = "..."` string pairs, and writes
locales/<lang>.lua with the same keys and placeholder TODO values.

Usage:
    python tools/localize.py hu
    python tools/localize.py fr --provider "human-review"

This script does NOT call any paid translation API by default.
If --provider is supplied, it is printed as guidance only.
Translations must be reviewed by a human before shipping.
"""

from __future__ import annotations

import argparse
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LOCALES = ROOT / "locales"
EN_FILE = LOCALES / "en.lua"

PAIR_RE = re.compile(r'^\s*([A-Za-z0-9_\.]+)\s*=\s*"((?:[^"\\]|\\.)*)"\s*,?\s*$')


def parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description="Create a TODO locale stub from locales/en.lua")
    p.add_argument("lang", help="Language code, e.g. hu, de, pt-BR")
    p.add_argument(
        "--provider",
        help="Optional guidance only (no API call is made). Example: 'human-review' or 'DeepL draft'",
    )
    return p.parse_args()


def load_pairs(path: Path) -> list[tuple[str, str]]:
    if not path.exists():
        raise FileNotFoundError(f"Missing source locale: {path}")
    pairs: list[tuple[str, str]] = []
    for line in path.read_text(encoding="utf-8").splitlines():
        m = PAIR_RE.match(line)
        if m:
            pairs.append((m.group(1), m.group(2)))
    if not pairs:
        raise ValueError(f"No key/value string pairs found in {path}")
    return pairs


def lua_escape(s: str) -> str:
    return s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")


def write_stub(lang: str, pairs: list[tuple[str, str]], provider: str | None) -> Path:
    LOCALES.mkdir(parents=True, exist_ok=True)
    out = LOCALES / f"{lang}.lua"
    lines = []
    lines.append(f"-- Locale stub: {lang}")
    lines.append("-- Generated from locales/en.lua by tools/localize.py")
    lines.append("-- TRANSLATIONS MUST BE REVIEWED BY A HUMAN before shipping.")
    lines.append("-- This file contains TODO placeholders; do not treat as final localization.")
    if provider:
        lines.append(f"-- Provider hint (guidance only, no API call made): {provider}")
    lines.append("return {")
    for key, value in pairs:
        placeholder = f"TODO:{lang}:{value}"
        lines.append(f'  {key} = "{lua_escape(placeholder)}",')
    lines.append("}")
    lines.append("")
    out.write_text("\n".join(lines), encoding="utf-8")
    return out


def main() -> None:
    args = parse_args()
    lang = args.lang.strip()
    if not re.fullmatch(r"[A-Za-z]{2,3}(?:[-_][A-Za-z0-9]{2,8})*", lang):
        raise SystemExit("Language code should look like 'hu', 'pt-BR', or 'zh-Hans'.")
    pairs = load_pairs(EN_FILE)
    if args.provider:
        print(f"Provider hint: {args.provider} (no paid/default API call will be made).")
    out = write_stub(lang, pairs, args.provider)
    print(f"Wrote {out} with {len(pairs)} keys. Human review required.")


if __name__ == "__main__":
    main()
