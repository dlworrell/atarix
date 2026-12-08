<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:d1e156a6-3c35-49d8-81c9-f4e160a0d21a
-->

# ATARIX ROM Monitor

This directory contains the ATARIX ROM monitor, written for ca65 (cc65) against [ATX-SPEC-022](../../../docs/architecture/ATX-SPEC-022-CPU-Card-Platform-Contract.md) EP-A.

Build the 64 KiB boot ROM with `src/firmware/monitor/build.sh [output-directory]`. CI builds it on every change (`.github/workflows/firmware-monitor.yml`). Running it waits for the RTL simulation ([ADR-0018](../../../docs/adr/ADR-0018-retire-mame-and-qemu-for-rtl-simulation.md)).

Milestone M0 implements the reset path, the boot banner, RAM sizing and a console echo loop.

The console transcript validator, `tests/conformance/check_banner.py`, checks the banner and, with `--echo-input`, the echo loop (each CR returned as CR LF). CI tests it against synthetic fixtures only, until the RTL simulation can run the ROM ([ATX-SPEC-022 Conformance](../../../docs/architecture/ATX-SPEC-022-CPU-Card-Platform-Contract.md#conformance)).

Initial goals:

```text
RESET
  -> initialize CPU state
  -> initialize stack and direct page
  -> initialize serial console
  -> print monitor banner
  -> enter command loop
```

Initial monitor commands are expected to include memory dump, memory edit, device list, service list, boot, and reset.
