"""Tests for the ATX-SPEC-020 coverage and measurement summary."""

import importlib.util
import pathlib
import unittest

PATH = pathlib.Path(__file__).resolve().parents[1] / "scripts/rtl/summarize_atx_spec_020.py"
SPEC = importlib.util.spec_from_file_location("summarize_atx_spec_020", PATH)
summary = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(summary)


def line(**fields):
    values = dict(status=0, lane=0, limit=4, probes=1, perm="11111", matches=1, gen=7,
                  audit_hold=0, resp_hold=0, cycles=7, scalar=1)
    values.update(fields)
    return "COVER seed=1 case=0 " + " ".join(f"{k}={v}" for k, v in values.items())


def complete_run():
    lines = [line(status=code) for code in summary.STATUS]
    lines += [line(lane=n) for n in range(16)]
    lines += [line(limit=n) for n in range(17)]
    lines += [line(probes=n) for n in range(1, 17)]
    lines += [line(status=2, perm="".join("0" if i == n else "1" for i in range(5))) for n in range(5)]
    lines += [line(matches=2), line(gen=0), line(gen=1)]
    lines += [line(audit_hold=n, resp_hold=n) for n in range(4)]
    lines += [f"COVER seed=1 case=0 reset_after={n}" for n in range(16)]
    return lines


class SummaryTests(unittest.TestCase):
    def test_complete_run_passes(self):
        coverage, _ = summary.summarize(summary.parse(complete_run()))
        self.assertEqual(coverage["missing"], [])
        self.assertTrue(coverage["complete"])

    def test_missing_lane_is_reported(self):
        lines = [text for text in complete_run() if " lane=15 " not in text]
        coverage, _ = summary.summarize(summary.parse(lines))
        self.assertEqual(coverage["missing"], ["hit_lane=15"])
        self.assertFalse(coverage["complete"])

    def test_empty_log_is_not_coverage(self):
        coverage, _ = summary.summarize(summary.parse(["ATX020 RANDOM RESULT PASS"]))
        self.assertFalse(coverage["complete"])

    def test_measurements(self):
        _, measured = summary.summarize(summary.parse([line(cycles=7), line(cycles=9)]))
        self.assertEqual(measured["by_status"]["OK"], {"min": 7, "mean": 8.0, "max": 9})


if __name__ == "__main__":
    unittest.main()
