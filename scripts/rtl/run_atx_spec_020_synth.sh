#!/usr/bin/env bash
# ECP5 build smoke test for the ATX-SPEC-020 lookup path.
#
# Synthesizes, places and routes for the ADR-0001 part (ULX3S, LFE5U-85F,
# CABGA381, speed grade 6) against the board's 25 MHz oscillator, and writes a
# utilization and timing summary.
#
# The design is built out of context: it has no pin constraints and no I/O
# timing, so the result shows that the logic fits and its internal paths meet
# the clock. It is not a board timing sign-off and no bitstream is produced.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILD_DIR="${ROOT_DIR}/build/rtl/atx_spec_020/synth"
ARTIFACT_DIR="${ROOT_DIR}/build/rtl/atx_spec_020/artifacts/synth"
TARGET_MHZ="${TARGET_MHZ:-25}"
TOPS=(atx_spec_020_accelerator atx_spec_020_system_wrapper)

for tool in yosys nextpnr-ecp5 python3; do
    command -v "${tool}" >/dev/null 2>&1 || {
        printf 'ERROR: %s not found on PATH.\n' "${tool}" >&2
        exit 127
    }
done

rm -rf "${BUILD_DIR}" "${ARTIFACT_DIR}"
mkdir -p "${BUILD_DIR}" "${ARTIFACT_DIR}"
cd "${ROOT_DIR}"

build() {
    local top="$1"
    yosys -q -l "${ARTIFACT_DIR}/${top}-yosys.log" -p "
        read_verilog -DSYNTHESIS \
            rtl/atarix/atx_audit_log_window.v \
            rtl/atarix/atx_simd_probe_core.v \
            rtl/atarix/atx_krapivin_stepper.v \
            rtl/atarix/atx_spec_020_accelerator.v \
            rtl/atarix/atx_spec_020_system_wrapper.v
        synth_ecp5 -top ${top} -json ${BUILD_DIR}/${top}.json
        check -assert
        select -assert-none t:\$dlatch t:\$_DLATCH_*"
    # Without --timing-allow-fail, a missed clock target fails the build.
    nextpnr-ecp5 --85k --package CABGA381 --speed 6 --out-of-context \
        --freq "${TARGET_MHZ}" --seed 1 \
        --json "${BUILD_DIR}/${top}.json" \
        --report "${ARTIFACT_DIR}/${top}-report.json" \
        --log "${ARTIFACT_DIR}/${top}-nextpnr.log" --quiet
}

pids=()
for top in "${TOPS[@]}"; do
    build "${top}" & pids+=($!)
done
status=0
for pid in "${pids[@]}"; do
    wait "${pid}" || status=1
done
if [ "${status}" -ne 0 ]; then
    printf 'ATX020 SYNTH RESULT FAIL\n'
    exit 1
fi

yosys -V > "${ARTIFACT_DIR}/tool-versions.txt"
nextpnr-ecp5 --version >> "${ARTIFACT_DIR}/tool-versions.txt" 2>&1

python3 - "${ARTIFACT_DIR}" "${TARGET_MHZ}" "${TOPS[@]}" <<'PY'
import json
import pathlib
import sys

folder, target, tops = pathlib.Path(sys.argv[1]), float(sys.argv[2]), sys.argv[3:]
cells = {"LUT4 and carry (TRELLIS_COMB)": "TRELLIS_COMB", "flip-flops": "TRELLIS_FF",
         "block RAM": "DP16KD", "distributed RAM": "TRELLIS_RAMW", "DSP multipliers": "MULT18X18D"}
summary = {"device": "LFE5U-85F CABGA381 speed 6", "target_mhz": target,
           "scope": "out of context: no pins, no I/O timing", "modules": {}}
for top in tops:
    report = json.loads((folder / f"{top}-report.json").read_text())
    clocks = report["fmax"]
    if len(clocks) != 1:
        sys.exit(f"ERROR: {top}: expected one clock, found {sorted(clocks)}")
    achieved = next(iter(clocks.values()))["achieved"]
    used = {name: report["utilization"].get(cell, {}).get("used", 0) for name, cell in cells.items()}
    if used["flip-flops"] == 0 or achieved < target:
        sys.exit(f"ERROR: {top}: empty build or {achieved:.1f} MHz is below {target} MHz")
    summary["modules"][top] = {"fmax_mhz": round(achieved, 2),
                               "critical_path_ns": round(1000 / achieved, 2), "used": used}
    print(f"ATX020 SYNTH {top} fmax={achieved:.1f}MHz " +
          " ".join(f"{cell}={used[name]}" for name, cell in cells.items()))
(folder / "summary.json").write_text(json.dumps(summary, indent=2) + "\n")
PY
printf 'ATX020 SYNTH RESULT PASS\n'
