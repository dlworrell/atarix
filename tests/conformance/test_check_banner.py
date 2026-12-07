# SPDX-FileCopyrightText: Donovan Worrell
# SPDX-License-Identifier: Apache-2.0
"""Fixture-only tests for the console banner and echo validator."""

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from check_banner import check, check_echo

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

# Raw serial bytes as the monitor sends them: CR LF line ends, then the echo.
# The echo is written out literally, not computed with expected_echo().
RAW_BANNER = b"\r\n" + GOOD.replace("\n", "\r\n").encode("ascii")
SENT = b"m 0\rhelp\n\r"
ECHOED = b"m 0\r\nhelp\n\r\n"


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


class EchoFixtureTests(unittest.TestCase):
    def test_echo_with_cr_as_cr_lf(self):
        self.assertEqual(check_echo(RAW_BANNER + ECHOED, SENT), [])
        self.assertEqual(check(RAW_BANNER.decode("ascii") + ECHOED.decode("ascii")), [])

    def test_cr_not_expanded(self):
        (finding,) = check_echo(RAW_BANNER + SENT, SENT)
        self.assertIn("echo differs at byte 4 after 'Ready.'", finding)

    def test_dead_receive_path_echoes_nothing(self):
        (finding,) = check_echo(RAW_BANNER, SENT)
        self.assertIn("echo differs at byte 0", finding)
        self.assertIn("0 received", finding)

    def test_doubled_and_truncated_echo(self):
        self.assertTrue(check_echo(RAW_BANNER + ECHOED + ECHOED, SENT))
        self.assertTrue(check_echo(RAW_BANNER + ECHOED[:-1], SENT))

    def test_translated_newlines_are_not_a_raw_capture(self):
        translated = (RAW_BANNER + ECHOED).replace(b"\r\n", b"\n")
        self.assertEqual(check_echo(translated, SENT),
                         ["echo: no 'Ready.' line ending in CR LF in the raw transcript"])

    def test_input_must_exercise_cr(self):
        message = ["echo input must contain a CR and at least one other byte"]
        self.assertEqual(check_echo(RAW_BANNER + b"help", b"help"), message)
        self.assertEqual(check_echo(RAW_BANNER + b"\r\n", b"\r"), message)

    def test_cli_echo_option(self):
        checker = Path(__file__).with_name("check_banner.py")
        with tempfile.TemporaryDirectory() as directory:
            transcript = Path(directory) / "console.raw"
            sent = Path(directory) / "sent.bin"
            sent.write_bytes(SENT)
            for data, code, message in (
                (RAW_BANNER + ECHOED, 0, "console echo of 10 sent bytes matches"),
                (RAW_BANNER + SENT, 1, "FAIL: echo differs at byte 4"),
                (RAW_BANNER, 1, "0 received"),
            ):
                with self.subTest(data=data):
                    transcript.write_bytes(data)
                    result = subprocess.run(
                        [sys.executable, str(checker), "--echo-input", str(sent), str(transcript)],
                        capture_output=True, text=True, check=False,
                    )
                    self.assertEqual(result.returncode, code)
                    self.assertIn(message, result.stdout + result.stderr)
            sent.write_bytes(b"\xff\r")
            transcript.write_bytes(RAW_BANNER)
            result = subprocess.run(
                [sys.executable, str(checker), "--echo-input", str(sent), str(transcript)],
                capture_output=True, text=True, check=False,
            )
            self.assertEqual(result.returncode, 1)
            self.assertIn("cannot read ASCII echo input", result.stderr)


if __name__ == "__main__":
    unittest.main()
