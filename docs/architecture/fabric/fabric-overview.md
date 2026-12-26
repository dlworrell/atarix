<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:0a152d84-6c6b-49ec-bce4-3854b2af962b
-->

# Fabric Overview

Status: Active

## Purpose

This is the first note on the fabric as one subsystem of Atarix. It says what the fabric is, what a CPU card sees of it, which rules apply to timing, interrupts and DMA, and what is still open. It collects what other documents decide, and links to them for exact registers and formats.

## Scope

The fabric is the part of Atarix that carries requests between cards and services. It is built in the ECP5 FPGA. It stays in this repository, as a subsystem. A separate repository would need its own decision.

**In scope**

- the bridge between a CPU card's local bus and the fabric
- routing of mailbox frames, interrupts and DMA
- the discovery image and the services the FPGA provides
- checks on requests that cross it

**Out of scope**

- the W65C816S local bus inside the card ([ADR-0003](../../adr/ADR-0003-local-cpu-bus.md))
- supervisor functions: power, reset and recovery ([Supervisor Management Fabric](../ATX-SPEC-016-Supervisor-Management-Fabric.md))
- what a capability means ([ATX-SPEC-003](../ATX-SPEC-003-Capability-Model.md))
- links between machines
- several CPU cards, which [ATX-SPEC-023](../ATX-SPEC-023-Multi-CPU-Card-Architecture.md) proposes

## Names

The documents use several words for related things:

| Name | Meaning |
|---|---|
| Fabric Controller | The FPGA design that implements the fabric ([Fabric Controller Architecture](../../hardware/fabric-controller-architecture-v1.md)) |
| Fabric Northbridge | The same design, seen from a CPU card |
| Bridge | The logic on the CPU card that turns bus cycles into fabric transactions ([CPU Card Architecture](../../hardware/cpu-card-architecture-v1.md)) |
| Management, Enumeration and Transport Fabric | Three responsibilities, not three devices ([decision record](../../adr/ADR-0022-three-fabric-architecture.md)). The supervisor leads the first. The Fabric Controller carries the other two |

## A CPU card is a node

```text
W65C816S local bus
    |
Bridge on the CPU card
    |
Fabric Controller (ECP5)
    |
Supervisor, services and other cards
```

The raw CPU bus does not leave the card. The card is a node with its own identity and its own bank 0.

## Kind of interface

The interface is a hybrid. Each part has one job:

| Part | Used for | State |
|---|---|---|
| Registers, in the I/O aperture `$00C000-$00DFFF` | Control, status, interrupts, timers, discovery | Defined for the Rev A emulation profile in [ATX-SPEC-022](../ATX-SPEC-022-CPU-Card-Platform-Contract.md#io-aperture) |
| Messages, as mailbox frames through data ports | Requests to services and their replies | [Mailbox protocol](../../specifications/mailbox-protocol-v1.md), implemented in the C library and the simulator |
| Memory windows, at `$F00000-$F7FFFF` | Large objects that the CPU reads or writes in place | Reserved and unmapped. [Issue 202](https://github.com/dlworrell/atarix/issues/202) |
| DMA, between CPU-local buffers and the fabric | Bulk data | Disabled. [Issue 203](https://github.com/dlworrell/atarix/issues/203) |

Registers and messages are enough to boot. Windows and DMA come later, and software must find out through discovery whether they exist.

An address on the CPU card is 24 bits and has no meaning outside the card. A fabric address and a handle are 64 bits ([data model](../../specifications/data-model-and-endianness-v1.md)). The bridge must check the whole 24-bit address: `$01C000` is RAM, although its low 16 bits match the I/O aperture.

## Timing and bus ownership

These are the concerns that the bridge design must answer. [Issue 201](https://github.com/dlworrell/atarix/issues/201) covers the numbers. The processor facts are from the [W65C816S datasheet](https://www.westerndesigncenter.com/wdc/documentation/w65c816s.pdf).

| Concern | Processor fact | What the bridge must do |
|---|---|---|
| Address latching | The bank address shares the data pins and is present only in the first half of the cycle (2.16) | Latch it with a transparent latch on the rising edge of PHI2 (7.6) |
| Valid cycles | Some cycles put an invalid address on the bus, with VDA and VPA both low (7.5) | Start no access on those cycles. A read of a data port or an acknowledge register has a side effect |
| Wait states | RDY low halts the processor, on reads and on writes (2.24, 7.17) | Hold RDY low until the fabric has answered |
| Stall limit | The clock may stop for any time (cycle time has no maximum, Table 4-2) | End a stall after a fixed time, return a defined value and record a fault |
| Interrupts during a stall | An interrupt waits for the current instruction to complete (2.18, 2.21) | Keep the longest stall short, because it adds to interrupt latency and to a supervisor NMI |
| Read-modify-write | MLB marks the locked cycles of ASL, DEC, INC, LSR, ROL, ROR, TRB and TSB (2.19) | Not let another master in between those cycles |
| Voltage | The minimum cycle time is 70 ns at 5 V and 125 ns at 3.3 V (Table 4-2) | Shift levels if the CPU runs from 5 V for the 14 MHz mode, or keep to 8 MHz at 3.3 V |

Inside the card, the CPU owns its bus. The fabric never masters it. The card's DMA shim moves data between the fabric and dedicated buffers ([CPU-Local DMA Memory](../../hardware/cpu-local-dma-memory-v1.md)). Between cards, the Fabric Controller arbitrates.

Long operations should not stall the CPU. They are sent as a message, and an interrupt reports the answer.

## Discovery and capability reporting

At boot:

1. The supervisor holds the CPU in reset until the fabric is ready ([boot sequence](../boot-sequence-v1.md)).
2. The ROM reads the fabric version and status.
3. The ROM reads the [discovery image](../../specifications/discovery-rom-format-v1.md) through a data port and checks its length, version and checksums.
4. The ROM lists resources and services in the Boot Information Block for the kernel.
5. The kernel asks for capabilities. Finding a service does not allow its use.

SYSDEF in the DRAC030 [65C816 XL/XE OS](https://drac030.krap.pl/en-specyfikacja.php) solves a similar problem on a small scale. It is a 128-byte file with the system version, the CPU type, the number of extra 64 KiB banks and a set of feature bits.

| SYSDEF idea | In Atarix |
|---|---|
| Programs test for a feature, not for a ROM version | Kept. Software tests for a record, not for a board revision |
| A missing file or a zero byte means the feature is absent | Kept in effect. A record that is not there means the service is not there |
| Reserved bytes read as zero | Kept, by the reserved-field rule of the data model |
| A fixed layout with a bit for each feature | Not kept. Cards vary, so discovery uses typed records with lengths |
| No checksum, and trusted as read | Not kept. Discovery data is checked, and it grants no authority |

## Interrupt ownership

- A device signals the fabric. The fabric's interrupt controller holds the pending and mask bits, and drives the CPU's IRQ ([interrupt architecture](../../specifications/interrupt-architecture-v1.md)).
- NMI belongs to the supervisor. No device or service uses it.
- ABORT is reserved for later protection work, and is not driven in the Rev A emulation profile.
- All sources start masked.
- The driver that clears a source is the one that acknowledges it. A level source returns if the device still asserts it.
- An interrupt says that something happened. It does not transfer ownership or grant authority.

How a kernel installs its handlers is open in [issue 200](https://github.com/dlworrell/atarix/issues/200).

## DMA ownership

- DMA is off after reset, and stays off until the capability model authorizes a transfer.
- The [DMA engine](../../specifications/dma-engine-v1.md) belongs to the fabric. A card asks for a transfer; it does not take the bus.
- A transfer needs a DMA capability and a capability for each of its source and destination.
- On a CPU card, DMA reaches only the DMA buffers. It never reaches the stack, the direct page or kernel structures.
- There is no implicit coherency. Ownership of a buffer passes by an explicit step.

The exact ownership states, and what revocation does to a running transfer, are open in [issue 203](https://github.com/dlworrell/atarix/issues/203).

## Enforcement

The W65C816S has no protection of its own ([65C816 constraints](../cpu/65c816-kernel-constraints.md#protection)). The bridge and the fabric are therefore the first place where a rule can hold against hostile code. The fabric checks ring, capability, length and bounds on each request that crosses it, and denies by default. Today the C simulator makes the ring and frame checks. No RTL does yet.

## What exists

| Part | State |
|---|---|
| Mailbox frames, ring checks, discovery parsing | Implemented and tested in C |
| Lookup accelerator, a fabric service | RTL, simulated and built for the ECP5 |
| Interrupt controller, timer, mailbox and discovery registers | Specified for the Rev A emulation profile. No RTL |
| Bridge, windows, DMA | Not started |

## Follow-up

| Subject | Where |
|---|---|
| Bridge transactions and memory windows (protocol) | [Issue 202](https://github.com/dlworrell/atarix/issues/202) |
| Timing and electrical interface | [Issue 201](https://github.com/dlworrell/atarix/issues/201) |
| Interrupt handlers and system calls | [Issue 200](https://github.com/dlworrell/atarix/issues/200) |
| DMA ownership | [Issue 203](https://github.com/dlworrell/atarix/issues/203) |
