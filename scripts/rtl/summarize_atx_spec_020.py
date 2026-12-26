#!/usr/bin/env python3
"""Turn the COVER lines of the ATX-SPEC-020 random regression into evidence.

Writes coverage.json (which required cases were exercised, and how often) and
measurements.json (cycles from request acceptance to response, not counting
cycles the testbench withheld ready). Exits 1 if any required case is missing,
so a passing run always means the stated coverage was reached.
"""

import argparse
import collections
import json
import pathlib
import re
import sys

STATUS = {0: "OK", 2: "INVALID_HEADER", 4: "CRC_MISMATCH", 5: "SEQUENCE_ERROR",
          9: "RING_DENIED", 10: "POLICY_DENIED", 11: "CAPABILITY_DENIED",
          14: "TIMEOUT", 15: "GENERATION_MISMATCH"}
PERMISSIONS = ("type", "crc", "ring", "capability", "policy")

# Every bin that must be hit at least once before the run may pass.
REQUIRED = {
    "status": list(STATUS.values()),
    "hit_lane": [str(n) for n in range(16)],
    "probe_limit": [str(n) for n in range(17)],
    "hit_probe_number": [str(n) for n in range(1, 17)],
    "sole_refusal": list(PERMISSIONS),
    "all_permissions_granted": ["yes"],
    "multiple_matches_in_group": ["yes"],
    "expected_generation": ["any", "match", "mismatch"],
    "audit_backpressure_cycles": [str(n) for n in range(4)],
    "response_backpressure_cycles": [str(n) for n in range(4)],
    "reset_after_cycles": [str(n) for n in range(16)],
}


def parse(lines):
    """Yield one dict of fields for each COVER line."""
    for line in lines:
        if line.startswith("COVER "):
            yield dict(re.findall(r"(\w+)=\s*(-?\w+)", line))


def summarize(records):
    hits = {group: collections.Counter() for group in REQUIRED}
    by_status = collections.defaultdict(list)
    by_probe = collections.defaultdict(list)
    scalar = []
    cases = 0
    for record in records:
        if "reset_after" in record:
            hits["reset_after_cycles"][record["reset_after"]] += 1
            continue
        cases += 1
        status = STATUS[int(record["status"])]
        cycles = int(record["cycles"])
        hits["status"][status] += 1
        hits["probe_limit"][record["limit"]] += 1
        hits["audit_backpressure_cycles"][record["audit_hold"]] += 1
        hits["response_backpressure_cycles"][record["resp_hold"]] += 1
        mode = int(record["gen"])
        hits["expected_generation"]["mismatch" if mode == 0 else "match" if mode < 4 else "any"] += 1
        refused = [name for name, bit in zip(PERMISSIONS, record["perm"]) if bit == "0"]
        if len(refused) == 1:
            hits["sole_refusal"][refused[0]] += 1
        elif not refused:
            hits["all_permissions_granted"]["yes"] += 1
        if status == "OK":
            hits["hit_lane"][record["lane"]] += 1
            hits["hit_probe_number"][record["probes"]] += 1
            by_probe[int(record["probes"])].append(cycles)
            if int(record["matches"]) > 1:
                hits["multiple_matches_in_group"]["yes"] += 1
        by_status[status].append(cycles)
        scalar.append(int(record["scalar"]))

    missing = [f"{group}={name}" for group, names in REQUIRED.items()
               for name in names if not hits[group][name]]
    coverage = {
        "cases": cases,
        "complete": not missing,
        "missing": missing,
        "bins": {group: {name: hits[group][name] for name in names}
                 for group, names in REQUIRED.items()},
    }

    def spread(values):
        return {"min": min(values), "mean": round(sum(values) / len(values), 2), "max": max(values)}

    measurements = {
        "unit": "clock cycles from request acceptance to response, excluding backpressure",
        "cases": cases,
        "by_status": {name: spread(values) for name, values in sorted(by_status.items())},
        "hit_by_probe_number": {str(n): spread(values) for n, values in sorted(by_probe.items())},
        "one_group_scan": {
            "simd_cycles": 1,
            "scalar_cycles": spread(scalar) if scalar else None,
            "note": "Comparison stage only. Not a measurement of system throughput.",
        },
    }
    return coverage, measurements


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=pathlib.Path)
    parser.add_argument("output", type=pathlib.Path, help="directory for the JSON files")
    args = parser.parse_args()

    coverage, measurements = summarize(parse(args.log.read_text().splitlines()))
    args.output.mkdir(parents=True, exist_ok=True)
    for name, content in (("coverage", coverage), ("measurements", measurements)):
        (args.output / f"{name}.json").write_text(json.dumps(content, indent=2) + "\n")

    if coverage["missing"]:
        print("ATX020 COVERAGE RESULT FAIL missing: " + ", ".join(coverage["missing"]))
        return 1
    print(f"ATX020 COVERAGE RESULT PASS cases={coverage['cases']} "
          f"bins={sum(len(names) for names in REQUIRED.values())}")
    for name, value in measurements["by_status"].items():
        print(f"ATX020 MEASURE {name} cycles min={value['min']} mean={value['mean']} max={value['max']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
