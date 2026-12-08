#!/usr/bin/env python3
# SPDX-FileCopyrightText: Donovan Worrell
# SPDX-License-Identifier: Apache-2.0
"""Validate the ATX-SPEC-022 EP-A banner fields in a console transcript.

With --echo-input, also check the M0 monitor's console echo loop: the bytes
the runner sent after `Ready.` must come back unchanged, with each CR as CR LF.
"""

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

# The monitor prints this line, then enters its echo loop (monitor.s `echo:`).
READY = b"Ready.\r\n"
CONTEXT = 8  # bytes shown on each side of an echo mismatch


def check(text: str) -> list[str]:
    """Return diagnostics for missing fields; the reset reason is presence-only."""
    lines = text.replace("\r\n", "\n").split("\n")
    return [
        f"{name} (/{pattern}/)"
        for name, pattern in REQUIRED
        if not any(re.match(pattern, line) for line in lines)
    ]


def expected_echo(sent: bytes) -> bytes:
    """What the M0 echo loop returns for `sent`: every byte, with CR as CR LF."""
    return sent.replace(b"\r", b"\r\n")


def check_echo(transcript: bytes, sent: bytes) -> list[str]:
    """Return diagnostics unless the raw bytes after `Ready.` CR LF echo `sent`.

    The transcript must be the raw serial capture, because newline translation
    would hide the CR LF expansion under test. Everything after the first
    `Ready.` line must be exactly the expected echo, so a dead receive path, a
    missing LF and a doubled echo all fail.
    """
    if b"\r" not in sent or not sent.strip(b"\r"):
        return ["echo input must contain a CR and at least one other byte"]
    start = transcript.find(READY)
    if start < 0:
        return ["echo: no 'Ready.' line ending in CR LF in the raw transcript"]
    got = transcript[start + len(READY):]
    want = expected_echo(sent)
    if got == want:
        return []
    at = next((i for i, (a, b) in enumerate(zip(got, want)) if a != b), min(len(got), len(want)))
    return [
        f"echo differs at byte {at} after 'Ready.': expected {want[at:at + CONTEXT]!r}, "
        f"got {got[at:at + CONTEXT]!r} ({len(want)} bytes expected, {len(got)} received)"
    ]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("transcript", type=Path)
    parser.add_argument(
        "--echo-input", type=Path, metavar="SENT",
        help="file holding the bytes sent to the console after 'Ready.'; "
             "TRANSCRIPT must then be the raw serial capture",
    )
    args = parser.parse_args(argv)
    try:
        raw = args.transcript.read_bytes()
        text = raw.decode("ascii")
    except (OSError, UnicodeError) as error:
        print(f"FAIL: cannot read ASCII console transcript: {error}", file=sys.stderr)
        return 1
    sent = None
    if args.echo_input is not None:
        try:
            sent = args.echo_input.read_bytes()
            sent.decode("ascii")
        except (OSError, UnicodeError) as error:
            print(f"FAIL: cannot read ASCII echo input: {error}", file=sys.stderr)
            return 1

    failures = [f"missing {item}" for item in check(text)]
    if sent is not None:
        failures += check_echo(raw, sent)
    if failures:
        for item in failures:
            print(f"FAIL: {item}", file=sys.stderr)
        return 1
    print("PASS: ATX-SPEC-022 EP-A console banner fields present in supplied transcript")
    if sent is not None:
        print(f"PASS: console echo of {len(sent)} sent bytes matches, with CR as CR LF")
    return 0


if __name__ == "__main__":
    sys.exit(main())
