<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:f8fb9386-b493-4ddc-aadb-48e582f4ebd9
-->

# ATX-SPEC-020 RTL CI

Status: Active
Owner: ATARIX
Scope: RTL validation for ATX-SPEC-020

## One-command Local Validation

From repository root:

```sh
bash scripts/rtl/run_atx_spec_020_sims.sh
```

The script performs the same validation used by GitHub Actions:

```text
1. Compile accelerator simulation.
2. Run accelerator simulation.
3. Require ATX020 RESULT PASS.
4. Compile module validation simulation.
5. Run module validation simulation.
6. Require ATX020 MODULES RESULT PASS.
7. Run the interface contract simulation and require ATX020 CONTRACT RESULT PASS.
8. Run the randomized regression for three fixed seeds.
9. Require every coverage bin and write the measurements.
10. Collect logs and VCD waveform files, and generate a summary file.
```

Two further checks need more tools. On Ubuntu 24.04, install `yosys`, `cvc5` and `nextpnr-ecp5`:

```sh
bash scripts/rtl/run_atx_spec_020_formal.sh
bash scripts/rtl/run_atx_spec_020_synth.sh
```

## GitHub Actions Workflow

Workflow file:

```text
.github/workflows/rtl-atx-spec-020.yml
```

The workflow has three jobs. Each uploads its logs and results.

```text
rtl-sim           scripts/rtl/run_atx_spec_020_sims.sh
rtl-formal        scripts/rtl/run_atx_spec_020_formal.sh
rtl-synth-ecp5    scripts/rtl/run_atx_spec_020_synth.sh
```

## Artifact Path

```text
build/rtl/atx_spec_020/artifacts/
```

Expected files:

```text
summary.txt
atx_spec_020_accelerator_tb.log
atx_spec_020_modules_tb.log
atx_spec_020_accelerator_tb.vcd
atx_spec_020_modules_tb.vcd
atx_spec_020_contract_tb.log
atx_spec_020_random_seed_<seed>.log
coverage.json
measurements.json
formal/summary.txt
synth/summary.json
```

## Pass Criteria

Accelerator simulation must print:

```text
ATX020 RESULT PASS
```

Module validation simulation must print:

```text
ATX020 MODULES RESULT PASS
```

Interface contract simulation, against the rules in [ADR-0019](../adr/ADR-0019-lookup-accelerator-interface-contract.md), must print:

```text
ATX020 CONTRACT RESULT PASS
```

Every random seed must print `ATX020 RANDOM RESULT PASS`, and the coverage summary must print:

```text
ATX020 COVERAGE RESULT PASS
```

The proof and the ECP5 build must print:

```text
ATX020 FORMAL RESULT PASS
ATX020 SYNTH RESULT PASS
```

## Coverage

`scripts/rtl/summarize_atx_spec_020.py` lists the required bins and fails the run when one is empty: every response status, every hit lane, every probe limit from 0 to 16, a hit at each probe from 1 to 16, each permission as the only refusal, pinned, mismatched and unpinned generations, backpressure of 0 to 3 cycles on both output channels, and a reset at each of 16 points in a request. The seeds are fixed, so a failure repeats exactly. A failing seed's log is kept as an artifact.

## Formal Properties

The properties are in `rtl/atarix/atx_spec_020_accelerator_formal.vh`. The proof is unbounded and holds for any probe order, because the stepper is replaced by an arbitrary function. It does not cover the stepper's own arithmetic, the bus shim, or clock-domain crossings.

## ECP5 Build

The build targets the part in [ADR-0001](../adr/ADR-0001-ulx3s-selection.md) at 25 MHz. It has no pin constraints and no I/O timing, so it shows that the logic fits and that its internal paths meet the clock. It is not a board timing sign-off, and no bitstream is produced.

| Module | Highest clock | Logic cells | Flip-flops | Multipliers |
| --- | --- | --- | --- | --- |
| Accelerator | 73.2 MHz | 1,130 | 586 | 1 |
| System wrapper, with audit window | 56.2 MHz | 1,529 | 595 | 1 |

Measured 2026-12-26 with Yosys 0.33 and nextpnr-ecp5 0.6. `synth/summary.json` holds the current figures.

## Measured Cycles

Clock cycles from request acceptance to response, without backpressure:

| Outcome | Cycles |
| --- | --- |
| Hit in the Nth group | 4 + 3N |
| Miss at a probe limit of N, where N is at least 1 | 4 + 3N |
| Unknown message type or CRC mismatch | 4 |
| Ring, capability or policy denial, or a probe limit of 0 | 5 |
| Table timeout or generation mismatch on the first group | 6 |

These come from simulation, not hardware. `measurements.json` holds the current figures.

## Scalar-versus-SIMD Gain Proxy

The module validation simulation logs the scalar baseline cycle count with a line like:

```text
PASS gain proxy simd=1-cycle combinational scalar_cycles=N
```

This is not a full system benchmark. It validates the expected probe-stage advantage:

```text
SIMD-style probe checks 16 control bytes in one combinational probe window.
Scalar baseline checks one control byte per cycle until match or lane 15.
```

## Migration Note

This document was moved from `rtl/atarix/ATX-SPEC-020-CI.md` so normative verification documentation resides under the authoritative Atarix documentation tree while remaining adjacent by reference to the RTL implementation it governs.
