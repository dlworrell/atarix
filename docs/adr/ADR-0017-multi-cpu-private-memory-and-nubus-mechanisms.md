<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:5fdadb3e-826e-4546-baf4-d771f5127e4d
-->

# ADR-0017: Multi-CPU Cards with Private Memory, Using NuBus Bus Mechanisms

Status: Proposed
Date: 2026-12-02
Owner: ATARIX
Implements: Catylist ADR-0000 (ring 0); [ADR-0001](ADR-0001-fabric-centric-architecture.md) fabric-centric architecture; [ADR-0003](ADR-0003-local-cpu-bus.md) local CPU bus
Specification: [ATX-SPEC-023](../architecture/ATX-SPEC-023-Multi-CPU-Card-Architecture.md)
Provenance: drafted by Claude (Anthropic) at the owner's request, 2026-12-02. Acceptance is the owner's decision.

## Context

The owner wants several W65C816 CPU cards in one Atarix machine (Rev D in [bus-architecture](../hardware/bus-architecture.md)). The owner's starting list, modelled on 1990s PC multiprocessing, is:

- each card with its own SDRAM, as much as one CPU can address;
- a cache on each card;
- an interprocessor interrupt (IPI) latch, a local APIC and an IOAPIC;
- spinlocks;
- a CPU ID set by DIP switch;
- whatever bus mechanism works with NuBus.

Existing drafts already constrain the answer:

- [cpu-card-architecture-v1](../hardware/cpu-card-architecture-v1.md) gives each card up to 16 MiB of local RAM and its own bank zero, and says "future multi-CPU systems must not require every CPU to share the same physical bank zero".
- ADR-0003 keeps the raw W65C816 bus on the card.
- [nubus-upa-influences-v1](../references/nubus-upa-influences-v1.md) says Atarix is "not electrically compatible" with NuBus, and took only discovery from it.
- [interrupt-architecture-v1](../specifications/interrupt-architecture-v1.md) leaves "multi-CPU delivery policy" open, and rules that interrupts notify but do not transfer authority.
- [ATX-SPEC-022](../architecture/ATX-SPEC-022-CPU-Card-Platform-Contract.md) proposes node ID `$0100` for the single EP-A CPU card.

## Decision

1. **Private memory, no shared-memory SMP.** Each CPU card keeps its execution memory private. CPUs cooperate through mailboxes, fabric memory services and DMA, not through a shared memory bus. The machine is a multicomputer on a backplane. The operating system may still schedule symmetrically, with one kernel instance per CPU.
2. **No hardware cache coherency across the backplane.** A card's cache serves only its own local memory. Fabric windows are uncached. DMA buffers are flushed and invalidated explicitly, as [cpu-local-dma-memory-v1](../hardware/cpu-local-dma-memory-v1.md) already requires.
3. **Borrow NuBus bus mechanisms as semantics, not electrically.** The ECP5 fabric implements these NuBus ideas: geographic slot IDs, fair arbitration by slot ID, a fixed address window per slot, interrupts sent as writes, resource locking for indivisible read-modify-write, and block transfers. The backplane stays electrically Atarix. Its DIN 41612 pinout must not match NuBus, so a NuBus card cannot be plugged in by mistake.
4. **The APIC roles map onto fabric blocks.**
   - The Fabric Northbridge routing table takes the IOAPIC role: it maps each device source to a target node or broadcast. The card-local `$00D100` controller's Route Target register stays reserved, as in EP-A. See [ATX-SPEC-023 device interrupt routing](../architecture/ATX-SPEC-023-Multi-CPU-Card-Architecture.md#device-interrupt-routing).
   - A small local interrupt block on each card, with a doorbell register, takes the local APIC role. An IPI is a doorbell write delivered as a fabric interrupt-signal transaction. It carries no data or authority: the work travels in a mailbox frame.
5. **Cross-card locks live in the Fabric Northbridge.** Lock registers are acquired by one atomic read and released by a write. Card-local locks keep using TSB/TRB. A W65C816 read-modify-write (MLB asserted) that targets another card uses a resource lock on that target only. No card holds the whole backplane across MLB.
6. **CPU identity comes from the slot, not a DIP switch.** The backplane wires a slot number to each slot, as NuBus did. A DIP switch may override it for bench testing. The supervisor rejects duplicate IDs at discovery. A CPU card's node ID is `$0100` plus its slot number, which keeps ATX-SPEC-022's `$0100` for slot 0.
7. **The supervisor starts the other CPUs.** The supervisor picks the boot CPU, holds the others in reset, and releases them after the boot CPU has published the CPU list. This takes the role of the PC startup IPI.
8. **Rev A cards carry the logic now.** The slot ID register, doorbell and lock client are on every CPU card from Rev A, and the backplane reserves their signals, even while Rev A runs one CPU.

## Evidence

- **Shared-bus SMP needs caches; the W65C816 has none.** Dual-Celeron workstations (Socket 370, 1998 to 2000) worked because the P6 core put snooping L2 caches, bus arbitration, a LOCK# signal and a local APIC in every processor. Most memory traffic stayed in each cache, so one shared bus could serve two CPUs. The W65C816 performs a bus cycle on nearly every clock and has no cache, so two CPUs on one shared memory bus would mostly wait for each other.
- **Private memory is already the plan.** cpu-card-architecture-v1 targets 16 MiB per card and per-card bank zero. Decision 1 follows from it rather than adding a new constraint.
- **The W65C816 already has the hooks.** MLB marks read-modify-write cycles. RDY can stall the static core indefinitely, so a bridge can hold the CPU while a fabric transaction completes. VPB marks vector fetches, which Vector Pull Rewrite uses.
- **NuBus already solved the multi-master problems.** Apple's *Designing Cards and Drivers for the Macintosh II and Macintosh SE* (1987), which follows the IEEE 1196 NuBus specification, documents card slot identification signals (/ID0 to /ID3), arbitration on /RQST and /ARB0 to /ARB3, attention cycles with bus locking and resource locking, interrupts by write transaction or by /NMRQ lines, block transfers, and a 96-pin, three-row connector. Each of these maps onto one Atarix need (ATX-SPEC-023, "NuBus mechanisms").

## Alternatives Considered

- **Shared-memory SMP on one bus.** Rejected: the bus becomes the bottleneck at two CPUs, and ADR-0003 already rejects a raw CPU bus on the backplane.
- **Coherent caches across the backplane (snooping or a directory).** Rejected: it is the most complex part of PC SMP, and private memory makes it unnecessary.
- **An electrically compatible NuBus backplane.** Not chosen. It would reverse the recorded "not electrically compatible" decision and bring back a single shared 32-bit bus. It remains possible later through its own ADR.
- **An asymmetric master and coprocessor design.** Not chosen as the architecture. With private memory and one kernel per CPU, a master-and-worker split is still possible as an operating-system policy.
- **A DIP switch as the only CPU ID.** Rejected as the primary source, because two cards can be set to the same ID. Kept as an override.

## Consequences

- The OS design moves towards one kernel per CPU with message passing (a multikernel), which suits the capability model.
- A task cannot migrate between CPUs without copying its memory. Scheduling across CPUs happens at task creation or by explicit migration.
- The fabric gains a lock-register block, an interrupt-signal transaction, a resource-lock transaction and per-slot address windows. They need register maps and RTL.
- ATX-SPEC-022 (EP-A) is unchanged. Its `$0100` node ID becomes slot 0 under Decision 6, if both are accepted.
- The two-card conformance requirements are defined in ATX-SPEC-023. The validation approach, including whether to use an emulator, is a separate owner decision; this ADR does not select one.

## Future Revisions

Revisit this ADR if:

- a later CPU card has a cache-friendly processor, which would make shared-memory SMP worth reconsidering;
- the owner chooses an electrically compatible NuBus backplane;
- lock-register contention or IPI latency measured in emulation or hardware shows the model does not scale to the planned slot count.

## Status History

| Date | Status | Decision |
| --- | --- | --- |
| 2026-12-02 | Proposed | Drafted with ATX-SPEC-023 at the owner's request. Awaiting owner review. |
