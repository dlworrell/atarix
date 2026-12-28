<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:47849e48-b891-4d70-bfd3-a89d3ed8385e
-->

# ATARIX System Specification v1

## Status

Adopted engineering specification for Rev A and Rev B development.

This document sets the objectives and scope of the first two revisions. Where a later specification covers a subject in detail, that specification applies. For what software sees on the CPU card, that is [ATX-SPEC-022](../architecture/ATX-SPEC-022-CPU-Card-Platform-Contract.md).

---

# 1. System Objectives

Rev A objectives:

- Boot a W65C816 successfully.
- Execute monitor firmware.
- Verify RAM.
- Verify ROM.
- Verify UART communications.
- Establish development workflow.

Rev B objectives:

- Introduce modularization.
- Add supervisor services.
- Add networking.
- Prepare for FPGA integration.

---

# 2. Processor

Primary CPU:

- Western Design Center W65C816S.

Operating modes:

- Native mode preferred.
- Emulation mode available for diagnostics.

Clock targets:

- Initial: 1 MHz debug clock.
- Normal bring-up: 4 MHz.
- Target operational range: 8–14 MHz depending on board implementation.

---

# 3. Memory Architecture

## Rev A Memory Map

```text
$000000-$0000FF Direct page
$000100-$0001FF Stack
$000200-$00BFFF General RAM
$00C000-$00DFFF I/O window
$00E000-$00FFFF ROM
```

This is bank `$00` of the map in ATX-SPEC-022, which also covers the other banks. An earlier version of this section kept `$008000-$00BFFF` as an expansion window. ATX-SPEC-022 makes it RAM, because the window had no defined user.

Vector table remains in ROM.

---

# 4. UART

Requirements:

- Console access
- Firmware upload
- Diagnostics

Candidate devices:

- 65C51-compatible UART
- FPGA UART implementation

Default rate:

- 115200 baud

---

# 5. Supervisor Controller

Responsibilities:

- Power sequencing
- Reset sequencing
- Recovery support
- Configuration storage
- Fault logging

Candidate families:

- RP2350
- STM32
- ESP32-S3

---

# 6. FPGA Fabric

Development target:

- ULX3S
- Lattice ECP5

Initial responsibilities:

- Address decode
- Interrupt routing
- Timers
- Mailboxes

Future responsibilities:

- DMA
- Discovery
- Capability enforcement assistance

---

# 7. Backplane

Initial slot types:

- CPU
- Service
- Fabric
- Accelerator

Design assumptions:

- Active backplane
- Supervisor visibility
- Slot isolation capability

---

# 8. Networking

Rev B networking:

- W5500 Ethernet

Functions:

- Firmware transfer
- Remote diagnostics
- Development support

---

# 9. Security Foundations

Principle:

Devices are not trusted by default.

Future systems should use:

- Capability grants
- DMA mediation
- Revocation mechanisms

---

# 10. Software Stack

Stage 1:

- ROM monitor
- Diagnostics

Stage 2:

- Loader
- Networking

Stage 3:

- Kernel
- Driver framework

Stage 4:

- Capability broker
- Multiprocessor services

Stage 5:

- Accelerator runtime

---

# 11. Deliverables

Rev A:

- Working CPU board
- ROM monitor
- Memory diagnostics
- UART console

Rev B:

- Supervisor services
- Ethernet support
- Modular architecture foundation

---

# 12. Open Engineering Decisions

- CPU card connector
- Backplane connector
- Final UART implementation
- Supervisor controller selection
- FPGA deployment strategy
- Register map finalization
- DMA architecture
- Discovery ROM format
- Capability encoding

This document establishes the baseline implementation target for ATARIX Rev A and Rev B.
