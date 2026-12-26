#!/usr/bin/env bash
# Prove the ATX-SPEC-020 accelerator properties in
# rtl/atarix/atx_spec_020_accelerator_formal.vh with Yosys and an SMT solver.
#
#   base       no property fails in the first steps after power-up
#   induction  if the properties hold for a few steps, they hold for the next
#
# Together these are an unbounded proof. The probe stepper is replaced by an
# arbitrary function, so the result holds for any probe sequence.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILD_DIR="${ROOT_DIR}/build/rtl/atx_spec_020/formal"
ARTIFACT_DIR="${ROOT_DIR}/build/rtl/atx_spec_020/artifacts/formal"
SOLVER="${SOLVER:-cvc5}"
BASE_DEPTH="${BASE_DEPTH:-7}"
INDUCTION_DEPTH="${INDUCTION_DEPTH:-3}"
TOP=atx_spec_020_accelerator

for tool in yosys yosys-smtbmc "${SOLVER}"; do
    command -v "${tool}" >/dev/null 2>&1 || {
        printf 'ERROR: %s not found on PATH.\n' "${tool}" >&2
        exit 127
    }
done

rm -rf "${BUILD_DIR}" "${ARTIFACT_DIR}"
mkdir -p "${BUILD_DIR}" "${ARTIFACT_DIR}"
cd "${ROOT_DIR}"

yosys -q -l "${ARTIFACT_DIR}/yosys-formal.log" -p "
    read_verilog -formal -sv -DFORMAL -DSYNTHESIS -Irtl/atarix \
        rtl/atarix/atx_simd_probe_core.v \
        rtl/atarix/atx_krapivin_stepper.v \
        rtl/atarix/atx_spec_020_accelerator.v
    prep -top ${TOP}
    cutpoint t:atx_krapivin_stepper
    flatten
    async2sync
    dffunmap
    opt_clean
    write_smt2 -wires ${BUILD_DIR}/${TOP}.smt2"

names=(base induction)
pids=()
run() {
    local name="$1"
    shift
    yosys-smtbmc --noprogress -s "${SOLVER}" "$@" \
        --dump-vcd "${ARTIFACT_DIR}/${name}.vcd" \
        "${BUILD_DIR}/${TOP}.smt2" > "${ARTIFACT_DIR}/${name}.log" 2>&1
}
run base -t "${BASE_DEPTH}" & pids+=($!)
run induction -i -t "${INDUCTION_DEPTH}" & pids+=($!)

status=0
for i in "${!pids[@]}"; do
    result=PASS
    wait "${pids[$i]}" || result=FAIL
    # smtbmc's exit status and its verdict line must agree.
    grep -q 'Status: PASSED' "${ARTIFACT_DIR}/${names[$i]}.log" || result=FAIL
    printf 'ATX020 FORMAL %s %s\n' "${names[$i]}" "${result}" | tee -a "${ARTIFACT_DIR}/summary.txt"
    if [ "${result}" = FAIL ]; then
        status=1
        tail -n 40 "${ARTIFACT_DIR}/${names[$i]}.log" >&2
    fi
done

if [ "${status}" -eq 0 ]; then
    printf 'ATX020 FORMAL RESULT PASS\n' | tee -a "${ARTIFACT_DIR}/summary.txt"
else
    printf 'ATX020 FORMAL RESULT FAIL\n' | tee -a "${ARTIFACT_DIR}/summary.txt"
fi
exit "${status}"
