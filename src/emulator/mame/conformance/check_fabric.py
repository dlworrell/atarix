#!/usr/bin/env python3
# SPDX-FileCopyrightText: Donovan Worrell
# SPDX-License-Identifier: Apache-2.0
"""ATX-SPEC-022 conformance check 2 (unmapped access) and the M0 fabric registers.

Reads the log written by fabric_conformance.lua. Every expected check must be
present and must pass, and the log must end with a passing RESULT line, so a
check that is dropped or never runs fails too. Exits 0 on pass, 1 on failure.
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

EXPECTED = [
    "fabric.version",
    "fabric.status_ready",
    "fault.clean_after_boot",
    "unassigned.read_C100",
    "fault.w1c_zero_keeps_bit",
    "fault.w1c_other_bits_keep_bit",
    "fault.w1c_bit0_clears",
    "unassigned.write_F00000",
    "unassigned.read_00DFFF",
    "unassigned.write_00DFFF",
    "unassigned.read_FEFFFF",
    "unassigned.write_FEFFFF",
    "rom.write_00E000",
    "rom.write_00FFFE",
    "rom.write_FF0000",
    "rom.write_FFFFFF",
    "rom.mirror_matches_bank_ff",
    "fabric.control_mask",
    "board.identity",
    "board.identity_read_only",
    "precedence.io_blocks",
    "precedence.ram",
]


def check(text: str) -> list[str]:
    lines = [line for line in text.replace("\r\n", "\n").split("\n") if line]
    problems = [line for line in lines if line.startswith("FAIL ")]
    passed = {line[5:] for line in lines if line.startswith("PASS ")}
    for name in EXPECTED:
        if name not in passed and not any(p.startswith(f"FAIL {name}:") for p in problems):
            problems.append(f"missing check {name}")
    if not lines or not re.fullmatch(r"RESULT PASS \d+/\d+", lines[-1]):
        problems.append("log does not end with a passing RESULT line")
    return problems


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("log", type=Path)
    args = parser.parse_args(argv)
    if not args.log.is_file():
        print(f"FAIL: {args.log} was not written (the autoboot script did not run)")
        return 1
    text = args.log.read_bytes().decode("ascii", "replace")
    print("--- conformance log ---")
    print(text, end="")
    print("-----------------------")
    problems = check(text)
    if problems:
        for item in problems:
            print(f"FAIL: {item}")
        return 1
    print(f"PASS: ATX-SPEC-022 conformance check 2 and M0 fabric registers ({len(EXPECTED)} checks)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
