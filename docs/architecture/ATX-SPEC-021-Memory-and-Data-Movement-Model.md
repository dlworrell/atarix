---
document: ATX-SPEC-021
title: Memory and Data Movement Model
type: Specification
status: Adopted
lifecycle: Adopted
version: 0.2
canonical_owner: ATX-100
canonical_section: Chapter 14
related:
  - ATX-SPEC-005
  - ATX-SPEC-009
  - ATX-SPEC-017
  - ATX-SPEC-018
  - ATX-SPEC-020
  - ATX-SPEC-091
implements:
  - include/atarix/memory.h
verified_by:
  - memory/test_memory_descriptor
---
<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:cff1fe5c-e294-42c4-98cc-ad0c8c36aeda
-->


# ATX-SPEC-021 Memory and Data Movement Model

## Status

Adopted v0.2. The sections marked **[Proposed]** were added for v0.3 and wait for the owner's acceptance.

## Purpose

This document defines the Atarix Memory and Data Movement Model.

Memory movement is a system resource.

ATX-SPEC-021 defines how Atarix moves data between CPUs, services, mailboxes, accelerators, storage, and fabric-attached devices without weakening authority, policy, audit, recovery, human readability, or compatibility semantics.

This specification covers:

- Memory classes, arenas and locality
- Memory ownership and accounting
- Buffer lifecycle and DMA authority
- Audit and recovery memory
- Data movement authority
- Copy, move, map, and share semantics
- Fabric transfer rules
- Zero-copy constraints
- Mailbox payload movement
- Lookup-accelerator memory access
- POSIX compatibility memory behavior
- Audit-window reconstruction for data movement
- Recovery-safe memory transfer behavior

## Core Rule

Data movement is not authority.

A component may copy, move, map, share, cache, stage, or accelerate access to data only after the relevant Atarix authority checks have succeeded.

Reachability is not permission.

No bus master, fabric node, lookup accelerator, cache, descriptor, or compatibility layer may treat physical addressability as authority.

## Human-Readable Abstraction Rule

Atarix must preserve human-readable architecture even when data movement is optimized.

Every optimized data movement path must provide an explainable projection.

Examples:

```text
copy operation      -> source, destination, length, authority, generation
shared mapping      -> owner, borrower, lifetime, revocation rule
fabric transfer     -> service route, mailbox sequence, audit event
cache promotion     -> original object, generation, validation rule
```

No memory optimization may become opaque authority.

## Audit Window Rule

Privileged or cross-domain data movement must be reconstructable inside a bounded audit window.

An audit window should answer:

- Who requested the movement?
- What object, buffer, page, record, or mailbox was involved?
- Which authority and policy checks applied?
- What source and destination domains participated?
- What generation, version, or lifecycle window applied?
- Was the operation completed, denied, aborted, retried, reconciled, or quarantined?

## Relationship To Other Specifications

This specification depends on:

- ATX-SPEC-001 Security Model
- ATX-SPEC-002 Authority Model
- ATX-SPEC-003 Capability Model
- ATX-SPEC-004 Lifecycle Model
- ATX-SPEC-005 Mailbox Model
- ATX-SPEC-006 Object Model
- ATX-SPEC-007 Namespace Model
- ATX-SPEC-008 Directory Service Model
- ATX-SPEC-009 Resource Model
- ATX-SPEC-010 Audit Model
- ATX-SPEC-011 Error Model
- ATX-SPEC-012 Versioning Model
- ATX-SPEC-013 Policy Model
- ATX-SPEC-015 POSIX Compatibility Model
- ATX-SPEC-017 Storage and Persistence Model
- ATX-SPEC-018 Recovery and Reconciliation Model
- ATX-SPEC-019 Service Model
- ATX-SPEC-020 Hash Table and Lookup Acceleration Model

This specification informs:

- Future fabric controller RTL
- Persistent storage pipelines
- POSIX compatibility memory behavior
- Lookup accelerator memory access
- Service-to-service payload routing
- Zero-copy data-plane design

## Design Goals

Atarix memory and data movement should provide:

- Explicit ownership
- Explicit authority checks
- Bounded transfer semantics
- Auditable movement
- Recovery-safe completion rules
- Low copy overhead where safe
- Clear separation between control-plane and data-plane behavior
- Compatibility with mailbox routing
- Compatibility with POSIX expectations
- Hardware-friendly bus and fabric behavior

Performance is valuable only when it preserves architecture semantics.

## Memory Classes

**[Proposed]** Each region of memory has one class. The class says who can reach it, what it survives and what may be put in it. It does not say who is allowed to use it: that needs a capability.

| Class | Where it is | Who reaches it | Survives | Used for |
|---|---|---|---|---|
| Processor | Bank 0 of a W65C816 card | That card's CPU | Nothing | Stacks, direct pages, interrupt data |
| Local | The card's own RAM | That card's CPU | Nothing | Code, kernel objects, arenas |
| DMA buffer | A dedicated area on the card | That CPU and the card's DMA shim, by turns | Nothing | Bulk transfers |
| Fabric | A memory service | Cards with a capability, through a window or DMA | Nothing, unless the service says more | Shared state and large objects |
| Device | Registers and device windows | The driver that owns the device | Nothing | Control. It is never treated as ordinary memory |
| Audit | Reserved buffers | Appended to by the audit path, read by authorized observers | As ATX-SPEC-010 and ATX-SPEC-017 say | Audit records only |
| Recovery | Reserved memory, and supervisor RAM | The recovery path | At most a restart | Fault records and the minimum state for recovery |
| Persistent | A store | The storage service | Loss of power | Stored objects (ATX-SPEC-017) |

Rules:

1. A region has one class at a time. A change of class is a release and a new allocation.
2. An allocation names the class that it needs. If that class is full, the allocation fails. It does not fall back to another class unless the caller listed that class.
3. Data moves to another class by one of the movement forms below. Reaching both regions is not enough.
4. Memory that passes to another owner is cleared first.
5. After a restart, retained contents are untrusted until they are checked.

[ATX-SPEC-022](ATX-SPEC-022-CPU-Card-Platform-Contract.md#address-map) and [ATX-SPEC-023](ATX-SPEC-023-Multi-CPU-Card-Architecture.md#memory) give the addresses. The first simulated machine has the processor, local and device classes only.

## Arenas

**[Proposed]** An arena is a region from which many small allocations are made, and which is released as a whole. It suits work with a clear end, such as one request, one message or one boot stage.

1. An arena has one owner, one class, one resource account, a fixed size limit and a named end.
2. The whole size is charged to the account when the arena is created. An allocation inside it then cannot fail because of another owner.
3. A full arena returns an error. It does not grow without a new charge and a check of the quota.
4. Everything in an arena has the lifetime of the arena. An object that must live longer is copied or moved out first.
5. An arena holds no object that needs its own cleanup, unless that cleanup is registered with the arena and runs before the release.
6. No reference to the inside of an arena leaves its owner's domain. Others get a handle, or a view with a lifetime and a revocation rule.
7. A release raises the generation of the arena. A handle with an older generation is refused.
8. A release waits for, or cancels, every transfer and loan that uses the arena. If the outcome is unknown, the arena is quarantined and not reused.
9. Data of different authority domains is not mixed in one arena.

A **pool** is the other basic form. It holds slots of one size that are released one at a time, each with its own generation. It suits objects such as capabilities, mailbox frames and table entries, whose lifetimes differ. A general heap is used only where neither fits.

## Buffer Lifecycle

**[Proposed]** A buffer is always in one of these states:

| State | Who may read or write | Next state |
|---|---|---|
| Free | Nobody | Owned |
| Owned | The owner | Lent, In transfer, Free |
| Lent | The borrower, within its access mode. The owner does not write | Owned, Quarantined |
| In transfer | The transfer engine only | Owned, Quarantined |
| Quarantined | The recovery path only | Free, after its state is known and it has been cleared |

- Every change of state is made by one party, and is visible to the other party before it uses the buffer.
- The contents are ready before a buffer is lent or handed to an engine. On a card with a cache, that includes the flush, and an invalidate before the owner reads the result.
- A move ends with a new owner. The old owner's references become stale at the same moment.
- When a loan expires or its capability is revoked, new access stops at once. The buffer is reused only when access that has already started is known to have ended.
- If the owner disappears, the buffer follows the cleanup rules of ATX-SPEC-004.

## DMA Authority

**[Proposed]** A DMA engine has no authority of its own. It carries out one validated descriptor for one requester.

1. The requester needs three things: the right to use DMA, read access to the source and write access to the destination. This is the rule of the [DMA engine](../specifications/dma-engine-v1.md#capability-validation).
2. All checks use a private copy of the descriptor. A later change to the original has no effect.
3. The range check includes the offset plus the length, without overflow, inside one object.
4. The access is for that transfer only. It ends on completion, failure, timeout, revocation or reset.
5. On a CPU card, DMA reaches only the DMA buffer class.
6. An accelerator that reads or writes memory follows the same rules.
7. An engine that cannot show that it has stopped is reset before its buffers are reused.

DMA stays disabled until these checks exist. [Issue 203](https://github.com/dlworrell/atarix/issues/203) covers the state bits, the hand-over on the card, and the tests.

## Audit And Recovery Memory

**[Proposed]**

- Audit and recovery memory is reserved at start-up. Ordinary allocations cannot use it, even when the rest is full.
- Audit buffers are written by appending. A producer cannot change or remove a record that it has written. When a buffer is full, the loss is counted, as ATX-SPEC-010 and ATX-SPEC-017 require.
- An audit record holds a copy of the facts that it needs. It does not refer to a buffer that may be reused.
- Supervisor memory is never operational scratch space (ATX-SPEC-009, ATX-SPEC-016).
- The recovery path does not allocate from memory that it is repairing. It works within its own reserve.
- Recovery memory holds evidence and progress. It does not hold usable capabilities.

## Locality

**[Proposed]** Distance is a cost that software can see. In order, from near to far: processor memory, local RAM, a fabric object, storage.

1. Work runs where its data is. ATX-SPEC-023 binds a task to the CPU that holds its memory, so moving the task means copying that memory.
2. Data used by one card stays on that card. Data that several cards change has one owner, and the others send messages to it.
3. Many small remote reads are replaced by one bounded copy, or by asking the owner to do the work.
4. On a W65C816 card, bank 0 is the scarcest memory. Only stacks, direct pages, interrupt data and data with a measured benefit go there ([constraints](cpu/65c816-kernel-constraints.md#bank-0)).
5. An object that code addresses with a 16-bit offset stays inside one 64 KiB bank.
6. An allocation may state a preferred place. The place is a hint, the class is a requirement, and neither is authority.
7. A nearer copy is a cache. It has the generation of its source and is never the only copy of a change.

Costs are measured before a design depends on them. The copy threshold between a mailbox payload, a copy and a lent buffer is not known yet.

## Accounting

**[Proposed]** ATX-SPEC-009 gives the general rules. For memory:

| Case | Charged to |
|---|---|
| Allocation, arena or pool | The account of the owner, by class, for the whole reserved size |
| Lent buffer | The owner. A borrower also has a limit on how much it may hold, so that it cannot keep the memory of others in use |
| Moved buffer | The new owner, who must have room before the move starts |
| Mailbox payload in a queue | The sender until it is accepted, then the receiver |
| DMA transfer | The requester, for the buffers and for its share of the engine |
| Audit and recovery reserve | The system |
| Quarantined memory | The system, and reported, until it is released |

The charge and the allocation succeed or fail together. The credit is given when the memory can be used again, not when its release is requested. The sum of all charges, the free memory and the reserves equals the memory of each class, and a check of that sum finds a leak.

## Initial Movement Forms

Atarix initially defines these movement forms.

### Copy

A copy creates a distinct destination representation while preserving the source.

Copies must preserve provenance metadata when crossing authority, policy, audit, or recovery boundaries.

### Move

A move transfers ownership or active responsibility from one domain to another.

Moves must have explicit lifecycle and recovery semantics.

### Map

A map creates an addressable view into data owned by another object, service, or memory domain.

Mappings must be revocable unless explicitly declared permanent by native object state and policy.

### Share

A share allows multiple authorized parties to access the same data under defined rules.

Sharing requires explicit authority, policy, lifetime, and recovery behavior.

### Fabric Transfer

A fabric transfer moves data without ordinary CPU copy loops.

A fabric engine is never authority.

Fabric movement must operate through explicit descriptors validated by capability, policy, lifecycle, generation, and recovery rules.

### Zero-Copy Path

Zero-copy is an optimization, not a permission model.

A zero-copy path may avoid data copying only when ownership, lifetime, authority, policy, audit, and recovery requirements remain explicit.

## Ownership Rule

Every data buffer must have an owner.

Ownership may belong to an object, service, mailbox domain, storage domain, compatibility personality, or fabric endpoint.

Borrowed access must identify:

- Owner
- Borrower
- Access mode
- Lifetime
- Generation
- Revocation rule
- Recovery outcome

## Descriptor Rule

External memory movement must be described by explicit descriptors.

A movement descriptor is not authority.

A descriptor may describe:

- Source identity
- Destination identity
- Source address or object reference
- Destination address or object reference
- Length
- Movement form
- Required access mode
- Expected generation
- Completion rule
- Audit projection rule
- Recovery rule

A descriptor must be validated before execution.

## Canonical Movement Descriptor v1

The initial public descriptor is `atarix_memory_descriptor_v1_t`.

It is intended to be small enough for mailbox-mediated setup and explicit enough for audit, validation, and future fabric execution.

Required fields:

```text
magic              descriptor format marker
version            descriptor version
flags              movement form and validation flags
source_object      source object, mailbox, buffer, or service identifier
source_offset      source-local byte offset
destination_object destination object, mailbox, buffer, or service identifier
destination_offset destination-local byte offset
length             requested byte length
capability_id      explicit capability authorizing the movement
generation         expected source or transfer generation
audit_hint         human-readable projection selector
```

Descriptor validation MUST reject:

- Null descriptors
- Invalid magic
- Unsupported version
- Zero-length transfers
- Missing capability identifiers
- Missing source identifiers
- Missing destination identifiers
- Invalid or reserved movement forms
- Lengths exceeding implementation limits

## Initial Movement Flags

Initial movement forms are encoded as flags:

```text
ATARIX_MEMORY_MOVE_COPY
ATARIX_MEMORY_MOVE_MOVE
ATARIX_MEMORY_MOVE_MAP
ATARIX_MEMORY_MOVE_SHARE
ATARIX_MEMORY_MOVE_FABRIC
ATARIX_MEMORY_MOVE_ZERO_COPY
```

Exactly one movement form should be selected for the initial validation profile.

## Initial Validation Statuses

Initial validation statuses:

```text
ATARIX_MEMORY_STATUS_OK
ATARIX_MEMORY_STATUS_NULL_DESCRIPTOR
ATARIX_MEMORY_STATUS_BAD_MAGIC
ATARIX_MEMORY_STATUS_BAD_VERSION
ATARIX_MEMORY_STATUS_ZERO_LENGTH
ATARIX_MEMORY_STATUS_MISSING_CAPABILITY
ATARIX_MEMORY_STATUS_MISSING_SOURCE
ATARIX_MEMORY_STATUS_MISSING_DESTINATION
ATARIX_MEMORY_STATUS_BAD_FLAGS
ATARIX_MEMORY_STATUS_LENGTH_EXCEEDED
```

## Mailbox Interaction

Mailbox messages may carry small payloads directly or may reference external buffers, descriptors, or data windows.

External references must be:

- Capability-checked
- Policy-checked
- Generation-aware
- Bounded by length
- Auditable
- Recovery-safe
- Non-authoritative by themselves

Mailbox control flow remains separate from bulk data movement.

## Lookup Accelerator Interaction

ATX-SPEC-020 lookup accelerators may fetch, inspect, or compare memory only through ATX-SPEC-021-compliant movement rules.

Lookup accelerators must not infer authority from reachable memory.

Accelerated reads must preserve:

- Registry identity
- Table generation
- Probe bounds
- Capability result
- Policy result
- Audit projection
- Recovery status

## POSIX Compatibility Interaction

POSIX compatibility memory behavior is a personality mapping over native Atarix memory movement.

POSIX read, write, mmap, pipe, socket, and descriptor behavior must not bypass native ownership, authority, audit, or recovery rules.

## Recovery Rule

Every cross-domain data movement operation must have a defined recovery outcome.

Valid outcomes include:

- Completed
- Denied
- Aborted before visibility
- Reconciled
- Retried under a new generation
- Quarantined

Unrecoverable ambiguous movement is forbidden.

## Initial Implementation Plan

The initial implementation should add:

- `include/atarix/memory.h`
- `src/memory.c`
- `tests/memory/test_memory_descriptor.c`
- Automake integration for the memory descriptor test
- AEMS traceability metadata
- Engineering Gate coverage through `make check`

## Initial Test Plan

The initial unit test must validate:

- A valid copy descriptor succeeds.
- Null descriptor fails.
- Bad magic fails.
- Bad version fails.
- Zero length fails.
- Missing capability fails.
- Missing source fails.
- Missing destination fails.
- Unknown flags fail.
- Excessive length fails.

## Tests For The Proposed Sections

**[Proposed]** Nothing implements these sections yet. An implementation has tests that show:

- An allocation fails when its class is full, and does not use another class.
- Memory that passes to another owner has been cleared.
- A handle to a released arena is refused.
- An arena is not released while a transfer uses it.
- A revoked loan stops new access, and the buffer is not reused early.
- A descriptor that is changed after submission has no effect on the transfer.
- An offset plus a length that overflows is refused.
- Ordinary allocations cannot use the audit reserve.
- A move without room in the new owner's account changes nothing.
- The charges, the free memory and the reserves add up after every failure path.

## Open Questions

- Which transfers require pre-commit audit rather than post-commit audit?
- How should zero-copy lifetimes be represented in the object model?
- How should POSIX mmap semantics map onto native Atarix movement forms?
- What minimum hardware signals are required for an ECP5 transfer descriptor gate?

## TODO

- Implement canonical movement descriptor layout.
- Add descriptor validation helper.
- Add tests and wire them into `make check`.
- Add ATX-100 Chapter 14 once this specification stabilizes.
