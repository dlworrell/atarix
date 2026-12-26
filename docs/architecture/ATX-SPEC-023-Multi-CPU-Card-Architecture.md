---
document: ATX-SPEC-023
title: Multi-CPU Card Architecture
type: Specification
status: Proposed
lifecycle: Proposed
version: 0.1
related:
  - ATX-SPEC-005
  - ATX-SPEC-016
  - ATX-SPEC-021
  - ATX-SPEC-022
builds_on:
  - docs/hardware/cpu-card-architecture-v1.md
  - docs/specifications/interrupt-architecture-v1.md
  - docs/hardware/cpu-local-dma-memory-v1.md
  - docs/hardware/bus-architecture.md
  - docs/hardware/backplane-spec.md
  - docs/hardware/clock-reset-spec.md
  - docs/references/nubus-upa-influences-v1.md
decided_by:
  - docs/adr/ADR-0017-multi-cpu-private-memory-and-nubus-mechanisms.md
---
<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:780d05a6-813d-42a4-87c0-fd6e7daf30e2
-->

# ATX-SPEC-023 Multi-CPU Card Architecture

## Status

Proposed v0.1 (Catylist ADR-0018). This Rev D specification is not normative until the owner approves it and ADR-0017 is accepted. Provenance: drafted by Claude (Anthropic) at the owner's request.

Values use the tags defined in [ATX-SPEC-022](ATX-SPEC-022-CPU-Card-Platform-Contract.md): **[Source]** comes unchanged from a named draft, and **[Proposed]** is new here. The governing decision is [ADR-0017](../adr/ADR-0017-multi-cpu-private-memory-and-nubus-mechanisms.md).

## Purpose

This spec defines how several W65C816 CPU cards share one Atarix machine: memory, caching, identity, interprocessor interrupts, interrupt routing, locks, bus mechanisms and start-up. It targets Rev D in [bus-architecture](../hardware/bus-architecture.md) ("multi-CPU and mediated resource experiments").

## Scope and doctrine

- **EP-A is unchanged.** ATX-SPEC-022 stays a single-CPU profile. The registers proposed here use addresses EP-A leaves free.
- **The W65C816 bus stays on the card** ([ADR-0003](../adr/ADR-0003-local-cpu-bus.md)).
- **Interrupts notify; they do not transfer ownership, grant authority or imply trust.** **[Source]** interrupt-architecture-v1. That applies to IPIs too.
- **Authority stays with the capability model.** No register here grants access to another card's memory. Fabric windows, locks and DMA remain capability-checked.
- **Out of scope:** backplane pinout, RTL structure, and the operating system's scheduler.

## The owner's list and where each item lands

| Requested | Atarix form | Section |
| --- | --- | --- |
| Local SDRAM, maximum per CPU | Fast SRAM for bank 0, SDRAM behind the bridge for the rest, up to `$EFFFFF` | [Memory](#memory) |
| Cache | Private cache for the card's own SDRAM only; no cross-card coherency | [Cache](#cache) |
| IPI latch, local APIC | Local node block with a doorbell, plus a new pending source in the card's interrupt controller | [Interprocessor interrupts](#interprocessor-interrupts) |
| IOAPIC | Routing table in the Fabric Northbridge | [Device interrupt routing](#device-interrupt-routing) |
| Spinlocks | TSB/TRB for card-local locks; Northbridge lock registers across cards; resource locks for remote read-modify-write | [Locks and atomics](#locks-and-atomics) |
| CPU ID by DIP switch | Geographic slot number from the backplane, DIP switch as an override | [CPU identity](#cpu-identity) |
| A bus mechanism that works with NuBus | NuBus mechanisms implemented as fabric semantics | [NuBus mechanisms](#nubus-mechanisms) |

## System model

Each CPU card is a node with private execution memory. Cards cooperate through mailboxes ([ATX-SPEC-005](ATX-SPEC-005-Mailbox-Model.md)), fabric memory services and DMA. There is no shared memory bus between CPUs. **[Proposed]**

```text
CPU card (slot n)                 Fabric Northbridge (ECP5)          CPU card (slot m)
  W65C816                           arbiter (fair, by slot ID)          W65C816
  SRAM bank 0 + SDRAM               lock registers                      SRAM bank 0 + SDRAM
  local cache (own SDRAM only)      device interrupt routing table      local cache
  local node block (ID, doorbell)   mailbox engine, DMA, discovery      local node block
  bridge  <------- fabric transactions ------->  <------- fabric transactions ------->  bridge
```

Reason: the W65C816 has no cache and uses the bus on nearly every cycle, so CPUs on one shared memory bus would mostly wait for each other (ADR-0017, Evidence).

## Memory

- **Address map.** Each card uses the ATX-SPEC-022 local map. CPU-local RAM fills `$000000-$00BFFF` and `$010000-$EFFFFF`. **[Source]** ATX-SPEC-022
- **Bank zero is per card.** **[Source]** cpu-card-architecture-v1, "Bank Zero Isolation"
- **Technology.** Bank 0 (direct page, stack, vectors, interrupt handlers, monitor workspace) uses zero-wait-state SRAM. Banks `$01` and up may use SDRAM behind the bridge FPGA, which inserts wait states with RDY on a row miss. This keeps interrupt entry deterministic. **[Proposed]** (cpu-card-architecture-v1 lists "mixed fast SRAM plus larger bridge-managed RAM" as an option.)
- **Refresh.** The bridge owns SDRAM refresh. Refresh stalls the CPU through RDY and never touches bank 0. **[Proposed]**

## Cache

- **What it caches.** Only the card's own SDRAM, to hide row-miss latency. It may be built from ECP5 block RAM in the bridge. **[Proposed]**
- **What it never caches.** The I/O aperture, the fabric and service windows (`$F00000-$F7FFFF`), the backplane BIOS aperture, and CPU-local DMA buffers. **[Proposed]**
- **Coherency.** None across cards. DMA buffers use explicit flush and invalidate, as [cpu-local-dma-memory-v1](../hardware/cpu-local-dma-memory-v1.md) requires ("no implicit coherency"). **[Source]**
- **Optional.** A card may omit the cache. Software must not depend on it except for speed. **[Proposed]**

## CPU identity

- **Source.** The backplane wires a 4-bit slot number to each slot, like the NuBus /ID0 to /ID3 signals. A DIP switch on the card may override it for bench use. **[Proposed]**
- **Node ID.** A CPU card's mailbox node ID is `$0100` plus its slot number. The card in slot 0 keeps ATX-SPEC-022's `$0100`. **[Proposed]**
- **Uniqueness.** The supervisor reads every card's ID at discovery and refuses to release a card whose ID duplicates another. It records the fault. **[Proposed]**
- **Reporting.** The ID appears in the local node block (below), in the card's discovery record, and in the BIB CPU list. **[Proposed]**

### Local node block `$00D700`

A new 256-byte block in the I/O aperture. **[Proposed]**

| Offset | Register | Access |
| --- | --- | --- |
| +00 | Slot number, 0 to 15 | Read only |
| +01 | ID source: 0 backplane slot, 1 DIP override | Read only |
| +02 to +03 | Node ID (`$0100` + slot) | Read only |
| +04 to +05 | Doorbell target node | Read/write |
| +06 | Doorbell: any write sends an IPI to the target node | Write only |
| +07 | Doorbell status: bit 0 busy, bit 1 last send rejected | Read only |
| +08 | Role: 0 boot CPU, 1 secondary CPU. Set by the supervisor before reset release. | Read only |

## Interprocessor interrupts

- **Sending.** The sender writes the target node to +04, then writes +06. The bridge sends a fabric interrupt-signal transaction: an ordinary write to the target slot's doorbell, the NuBus "interrupt by write" mechanism. **[Proposed]**
- **Receiving.** The target's interrupt controller (`$00D100`) sets pending source **10, Interprocessor**. It follows the same Pending, Mask and Acknowledge rules as sources 0 to 9. **[Proposed]**
- **Content.** An IPI carries no data. The sender puts the work in a mailbox frame first, then rings the doorbell. Several IPIs before acknowledgement coalesce into one pending bit; the receiver drains its mailbox. **[Proposed]**
- **Rejection.** A doorbell to a node that does not exist, or that is held in reset, sets doorbell status bit 1 and is logged by the fabric. **[Proposed]**
- **Priority.** Source 10 ranks immediately below Timer in the fixed priority order of interrupt-architecture-v1. **[Proposed]**

## Device interrupt routing

- **Card side.** Each card's `$00D100` controller acts as its local interrupt controller. Its Route Target register stays reserved, as in EP-A. **[Proposed]**
- **Fabric side.** The Fabric Northbridge holds a routing table that maps each device source to a target node or to broadcast. It takes the IOAPIC role. Device cards raise requests on a per-slot request line (like NuBus /NMRQ) or by write. **[Proposed]**
- **Policy.** The first policy is fixed ownership: the boot CPU owns every source until the OS reassigns it. Round-robin and supervisor-directed policies stay open, as interrupt-architecture-v1 lists. **[Proposed]**
- **NMI.** NMIB stays supervisor-only on each card. **[Source]** ATX-SPEC-022

## Locks and atomics

| Lock scope | Mechanism | Tag |
| --- | --- | --- |
| Within one card | TSB/TRB on card-local memory. The W65C816 asserts MLB for the whole read-modify-write. | [Source] W65C816S datasheet |
| Across cards | Northbridge lock registers | [Proposed] |
| A read-modify-write to memory exposed by another card | Resource lock on that target only | [Proposed] |

### Fabric lock registers `$00D800`

A new 256-byte block, decoded by the bridge and served by the Northbridge. **[Proposed]**

- **Count.** 32 locks at +00 to +1F, one byte each. Other offsets are reserved.
- **Acquire.** Reading a lock register is one atomic fabric transaction. A free lock returns `$00` and records the reader's node as owner. A held lock returns `$80` plus the owner's slot number, including when the reader already owns it.
- **Release.** The owner writes `$00`. A write by any other node is ignored and sets Fabric Fault Status bit 3, "lock release by non-owner".
- **Reset.** A card reset releases every lock that card held, and the fabric logs it.
- **Use.** Spin with a back-off delay, so a waiting CPU does not saturate the fabric. Hold locks briefly; long-lived ownership belongs in the capability model, not in a lock.

### Resource lock for remote read-modify-write

When the bridge sees MLB during an access to another card's exposed window, it issues a resource lock to that target slot (the NuBus attention-resource-lock mechanism). It ends the lock after the write cycle. Other masters keep using the fabric for every other target in the meantime. A lock held past a timeout is broken and reported as a fabric fault. **[Proposed]**

No card ever holds the whole fabric across MLB. **[Proposed]**

## NuBus mechanisms

Atarix stays electrically its own design ([nubus-upa-influences-v1](../references/nubus-upa-influences-v1.md)). The fabric implements these NuBus mechanisms as behaviour. **[Proposed]**

| NuBus mechanism | Atarix use |
| --- | --- |
| Geographic slot ID (/ID0 to /ID3) | CPU and card identity; node ID = `$0100` + slot for CPU cards |
| Arbitration by slot ID (/RQST, /ARB0 to /ARB3), with fairness | Fabric arbiter: among waiting requesters the highest slot wins, and a requester that has just been served does not request again until the others waiting have been served. Applies to CPU bridges and DMA engines. The ECP5 may implement it centrally. |
| A fixed address window per slot | Each slot owns a window in fabric address space for its mailbox, doorbell, discovery ROM and exposed DMA buffers. The 24-bit W65C816 reaches a chosen slot's window through `$F00000-$F7FFFF`, selected by a bridge register. |
| Interrupt by write transaction | IPIs: a doorbell write |
| Per-slot request line (/NMRQ) | Device interrupt requests into the routing table |
| Attention cycles: bus locking and resource locking | Resource lock for remote read-modify-write. Whole-bus locking is not used. |
| Block transfers | DMA between slots' exposed buffers, capability-checked |
| Declaration ROM | Discovery ROM. **[Source]** nubus-upa-influences-v1 |
| Coherency left to software | Matches "no implicit coherency". **[Source]** cpu-local-dma-memory-v1 |

### Connector safety

Real NuBus uses a 96-pin, three-row DIN 41612 connector, the same connector family Atarix uses. The Atarix pinout must differ from NuBus so that a NuBus card cannot be fitted by mistake, for example by using a different connector variant, keying, or power pins. **[Proposed]**

## Start-up

1. **Hold.** At power-on, the supervisor holds every CPU card in Recovery Hold-In-Reset. **[Source]** cpu-card-architecture-v1, reset modes
2. **Choose.** The supervisor reads all slot IDs, rejects duplicates, and picks the boot CPU: the lowest-numbered CPU slot unless configured otherwise. It sets Role to 0 on that card and 1 on the others. **[Proposed]**
3. **Boot.** It releases the boot CPU, which runs the boot sequence and the backplane BIOS hand-off as ATX-SPEC-022 describes. **[Source]** ATX-SPEC-022
4. **Publish.** The boot CPU adds a CPU list TLV to the BIB: node ID, slot, local RAM size and features for each CPU. It then asks the supervisor to start the secondary CPUs. **[Proposed]**
5. **Release.** The supervisor releases the secondary CPUs. Each runs its local ROM, sees Role = 1, initialises its own bank 0, and waits on its mailbox for a kernel image or a start message. **[Proposed]**

The supervisor's release replaces the PC startup IPI. A secondary CPU never runs the backplane BIOS.

## Software model

- One kernel instance per CPU, each in its own memory. **[Proposed]**
- Kernels communicate by mailbox frames and IPIs. Shared state lives in fabric memory services and is guarded by fabric lock registers. **[Proposed]**
- A task runs on the CPU that holds its memory. Moving it means copying it. **[Proposed]**

## Conformance (future)

Conformance requires the following behavior with two or more CPU cards, whether implemented in hardware or modeled in a validation environment. This specification does not select or require an emulator:

1. Each card reads a unique slot number and node ID, and the supervisor refuses a duplicate.
2. The boot CPU publishes a BIB CPU list that matches the installed cards.
3. A doorbell write sets pending source 10 on the target only, and a doorbell to an empty slot is rejected.
4. Two CPUs contending for one fabric lock never both see `$00`, and a non-owner release sets Fault Status bit 3.
5. A remote TSB under resource lock is indivisible while other slots' traffic continues.
6. Under contention, the arbiter serves every waiting requester before serving any one of them twice.

## Open questions for the owner

1. **Slot count.** NuBus's 4-bit ID allows 16 slots. Is 16 the Atarix maximum, and how many may be CPU slots?
2. **Lock count.** Are 32 fabric locks enough, or should locks be allocated through the capability model?
3. **Window layout.** How should `$F00000-$F7FFFF` be split between the selected slot window and fabric services?
4. **Cache.** Should the Rev A card include a cache at all, or wait until SDRAM latency is measured?
5. **Boot CPU choice.** Lowest slot, or supervisor-configured?
6. **Two-card verification.** Which validation approach should be used for the first two-card conformance run?
