# SPDX-FileCopyrightText: Donovan Worrell
# SPDX-License-Identifier: Apache-2.0
"""Fixture-only tests for the console banner validator."""

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from check_banner import check

# A synthetic transcript, not captured ROM output. The RAM expectation is
# deliberately literal so changing the checker's formula cannot change it.
GOOD = """ATARIX ROM Monitor
ROM Version: 0.1
Reset Reason: power on
CPU Mode: native 65C816
Board Revision: $0A
Detected RAM: 15344 KiB
Ready.
"""


class BannerFixtureTests(unittest.TestCase):
    def test_lf_and_serial_crlf(self):
        self.assertEqual(check(GOOD), [])
        self.assertEqual(check(GOOD.replace("\n", "\r\n")), [])

    def test_wrong_ram_and_missing_ready(self):
        bad = GOOD.replace("15344 KiB", "15360 KiB").replace("Ready.\n", "")
        self.assertEqual([finding.split(" (", 1)[0] for finding in check(bad)],
                         ["detected RAM", "ready"])

    def test_nonmatching_board_revision_and_blank_reset_reason(self):
        bad = GOOD.replace("$0A", "$0").replace("power on", "")
        self.assertEqual([finding.split(" (", 1)[0] for finding in check(bad)],
                         ["reset reason", "board revision"])

    def test_blank_rom_version_and_wrong_cpu_mode(self):
        bad = GOOD.replace("ROM Version: 0.1", "ROM Version: ").replace("native 65C816", "emulation 6502")
        self.assertEqual([finding.split(" (", 1)[0] for finding in check(bad)],
                         ["ROM version", "CPU mode"])

    def test_cli_exit_codes_and_scope(self):
        checker = Path(__file__).with_name("check_banner.py")
        with tempfile.TemporaryDirectory() as directory:
            transcript = Path(directory) / "console.txt"
            for data, code, message in (
                (GOOD.encode("ascii"), 0, "supplied transcript"),
                (GOOD.replace("ATARIX", "Wrong").encode("ascii"), 1, "missing banner"),
                (b"\xff", 1, "cannot read ASCII console transcript"),
                (None, 1, "cannot read ASCII console transcript"),
            ):
                with self.subTest(data=data):
                    if data is None:
                        transcript.unlink()
                    else:
                        transcript.write_bytes(data)
                    result = subprocess.run(
                        [sys.executable, str(checker), str(transcript)],
                        capture_output=True, text=True, check=False,
                    )
                    self.assertEqual(result.returncode, code)
                    self.assertIn(message, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()
