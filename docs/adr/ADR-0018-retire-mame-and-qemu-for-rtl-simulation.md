<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:2bdec93d-0fa8-49ba-9189-a76edc00fdf5
-->

# ADR-0018: Retire MAME and QEMU; Simulate the Hardware as RTL

Status: Accepted
Date: 2026-12-03
Owner: ATARIX
Decision authority: Donovan Worrell
Supersedes: [ADR-0016](ADR-0016-cpu-card-emulation-with-mame.md) (now Rejected)
Specification: [ATX-SPEC-022](../architecture/ATX-SPEC-022-CPU-Card-Platform-Contract.md) EP-A (unchanged)
Implements: Catylist ADR-0000 (ring 0); [ADR-0014](ADR-0014-testing-and-verification-strategy.md) testing and verification strategy
Provenance: decision by the owner on 2026-12-03; written by Claude (Anthropic); no independent review asserted (Catylist ADR-0007 §2.6).

## Context

ADR-0016 proposed running the CPU card in MAME, with the supervisor and the Fabric Northbridge as behavioural models inside a MAME machine driver. QEMU had already been ruled out. ADR-0016 stayed Proposed, and milestone M0 (memory map, boot ROM, UART console) landed under `src/emulator/mame/` with a CI workflow that builds the driver on a pinned MAME release.

ADR-0016 itself named the main risk: behavioural models drift from the ECP5 RTL and the RP2350 firmware, and RTL co-simulation was listed as a possible later step. Atarix already has RTL: `rtl/atarix/` implements ATX-SPEC-020 and is simulated in CI with Icarus Verilog (`.github/workflows/rtl-atx-spec-020.yml`).

The owner has decided to stop the MAME and QEMU paths and to look for a way to simulate the hardware itself, in Verilog, on a programmable gate array grid.

## Decision

1. **MAME and QEMU are retired.** Atarix does not emulate the CPU card in MAME or QEMU. ADR-0016 is Rejected and superseded by this record.
2. **The MAME machine driver and its CI are removed.** `src/emulator/mame/` and `.github/workflows/emulator-ep-a.yml` are deleted. The fitment findings against them (atarix #143 and #144) are resolved by the removal.
3. **The hardware is simulated as RTL.** The emulated machine becomes a Verilog model of the EP-A system: the CPU card, the Fabric Northbridge and the supervisor interface, simulated in software and, where useful, run on an FPGA grid. It builds on `rtl/atarix/`. The simulator for the whole system, the W65C816 core and the FPGA platform are not chosen yet. Each choice is a later ADR.
4. **ATX-SPEC-022 is unchanged.** It defines the machine, not the emulator. Its emulator obligations and conformance checks now apply to the RTL simulation. Behaviour tagged **[Emulator only]** stays tagged; the simulation may provide it, and the OS still must not depend on it.
5. **The ROM monitor stays.** `src/firmware/monitor/` targets ATX-SPEC-022, not MAME. Its build keeps running in CI on its own.
6. **Shared rules stay shared.** ADR-0016 decision 4 carries over: the simulation rejects mailbox frames and parses discovery images with the same rules and test vectors as `src/sim/`, `tools/mkdiscovery` and `include/atarix/bib_reader.h`.

## Consequences

- **No emulated CPU card exists until the RTL path is chosen.** Firmware and OS work that needed MAME waits for the RTL simulation, or runs against `src/sim/` and host-side models.
- **One model instead of two.** The RTL is both the simulation and the hardware design, so the behavioural-model drift ADR-0016 warned about goes away.
- **The ADR-0016 licensing question is closed.** No GPL-2.0 MAME code is combined with Atarix code.
- **Recovery.** The removed driver and workflow remain in git history (`git show <commit>^:src/emulator/mame/`) if this decision is reversed.

## Status History

| Date | Status | Decision |
| --- | --- | --- |
| 2026-12-03 | Accepted | Owner decision to drop MAME and QEMU in favour of RTL simulation. |
