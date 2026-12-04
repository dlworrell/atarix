#!/usr/bin/env python3
# SPDX-FileCopyrightText: Donovan Worrell
# SPDX-License-Identifier: Apache-2.0
"""Validate the ATX-SPEC-022 EP-A banner fields in a console transcript."""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

# EP-A RAM: $000000-$00BFFF (48 KiB) plus banks $01-$EF (239 × 64 KiB).
EP_A_RAM_KIB = 48 + 239 * 64

REQUIRED = (
    ("banner", r"^ATARIX ROM Monitor$"),
    ("ROM version", r"^ROM Version: \S+$"),
    ("reset reason", r"^Reset Reason: \S.*$"),
    ("CPU mode", r"^CPU Mode: native 65C816$"),
    ("board revision", r"^Board Revision: \$[0-9A-F]{2}$"),
    ("detected RAM", rf"^Detected RAM: {EP_A_RAM_KIB} KiB$"),
    ("ready", r"^Ready\.$"),
)


def check(text: str) -> list[str]:
    """Return diagnostics for missing fields; the reset reason is presence-only."""
    lines = text.replace("\r\n", "\n").split("\n")
    return [
        f"{name} (/{pattern}/)"
        for name, pattern in REQUIRED
        if not any(re.match(pattern, line) for line in lines)
    ]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("transcript", type=Path)
    args = parser.parse_args(argv)
    try:
        text = args.transcript.read_bytes().decode("ascii")
    except (OSError, UnicodeError) as error:
        print(f"FAIL: cannot read ASCII console transcript: {error}", file=sys.stderr)
        return 1

    missing = check(text)
    if missing:
        for item in missing:
            print(f"FAIL: missing {item}", file=sys.stderr)
        return 1
    print("PASS: ATX-SPEC-022 EP-A console banner fields present in supplied transcript")
    return 0


if __name__ == "__main__":
    sys.exit(main())
