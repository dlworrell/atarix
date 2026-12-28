<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:8ee4c306-d02a-4f05-a150-ec64dd74abc4
-->

# Documentation Gaps

Status: Active

Date: 2026-12-26

## Purpose

This page lists the documents Atarix needs and does not have, and the documents that disagree with each other. It comes from the [document inventory](project-zero-document-inventory.csv) and from a search for documents that others name but that do not exist. Each entry has a follow-up issue or a decision to defer it, with the reason.

## Missing documents

| Gap | Type | Decision |
|---|---|---|
| ATX-SPEC-012 Versioning Model | Specification | [Issue 193](https://github.com/dlworrell/atarix/issues/193) |
| ATX-SPEC-017 Storage and Persistence Model | Specification | [Issue 194](https://github.com/dlworrell/atarix/issues/194) |
| Interrupt handler and system call ABI | Specification | [Issue 200](https://github.com/dlworrell/atarix/issues/200) |
| CPU card bridge timing and electrical interface | Specification | [Issue 201](https://github.com/dlworrell/atarix/issues/201) |
| Bridge transactions and fabric memory windows | Specification | [Issue 202](https://github.com/dlworrell/atarix/issues/202) |
| DMA ownership rule | Specification | [Issue 203](https://github.com/dlworrell/atarix/issues/203) |
| DMA descriptor format and fabric register map, as separate documents | Specification | Deferred until DMA is implemented. [DMA Engine](../specifications/dma-engine-v1.md) and [Register Map](../specifications/register-map-v1.md) hold the current text |
| Kernel ABI beyond system calls, and kernel memory layout | Specification | Deferred until kernel work starts. [ABI v1](../specifications/abi-v1.md) covers firmware and early C code. The [65C816 constraints](../architecture/cpu/65c816-kernel-constraints.md) list what it must respect |
| Backplane and CPU card pinouts, backplane BIOS, vector pull rewrite | Specification | Deferred until board design starts. The simulated machine of ATX-SPEC-022 does not use them |
| Registries for audit events, error codes and authority classes | Specification | Deferred until an implementation needs shared values. Architecture Review 002 names them |
| ATX-100 chapters: 18 of 22 are not written | Architecture | Deferred. A chapter is written when its source specifications are stable, as ATX-100 says |
| `CONTRIBUTING.md` and a `LICENSE` file at the root | Process | Deferred. The [documentation index](../README.md#where-to-start) lists what a contributor reads, and the license text is in `LICENSES/` |

## Documents that already cover a candidate gap

| Candidate | Covered by |
|---|---|
| Documentation map and architecture index | [Documentation index](../README.md) and [ATX-100](../architecture/ATX-100/index.md) |
| System philosophy | [Architectural Philosophy](../design/ATX-DESIGN-001-Architectural-Philosophy.md) |
| Memory model overview | [ATX-SPEC-021](../architecture/ATX-SPEC-021-Memory-and-Data-Movement-Model.md) and [Address Space Architecture](../architecture/address-space-architecture.md) |
| Boot process overview | [Boot Sequence](../architecture/boot-sequence-v1.md) |
| 65C816 constraints and fabric overview | [65C816 Constraints on the Kernel](../architecture/cpu/65c816-kernel-constraints.md) and [Fabric Overview](../architecture/fabric/fabric-overview.md) |
| Toolchain overview | [Toolchain and Build Strategy](../engineering/toolchain-and-build-strategy-v1.md) |

## Documents that disagree or overlap

| Subject | State |
|---|---|
| Discovery ROM format | Settled. The code implements [v1](../specifications/discovery-rom-format-v1.md), and the older document says so |
| Identity EEPROM record | Settled. The header file implements [v1](../specifications/identity-eeprom-v1.md), which now also holds the management objects and the write policy |
| Order of the driver and service rings | Settled. Every document uses the order of the [ring decision record](../adr/ADR-0024-ring-security-model.md), as the code does |
| Timestamp unit | Settled. The [data model](../specifications/data-model-and-endianness-v1.md#timestamps) uses microseconds |
| Rev A memory map | Settled. [ATX-SPEC-022](../architecture/ATX-SPEC-022-CPU-Card-Platform-Contract.md) gives the map, and the other documents defer to it |
| Overlapping models marked `merge later` in the inventory | Settled. Each older document names its successor. [Core Doctrines](../architecture/core-doctrines.md) stays as the review checklist for ADR-0027 |
| Register use at kernel entry | Open. [ABI v1](../specifications/abi-v1.md) and ATX-SPEC-022 differ. It is an [owner question](../architecture/ATX-SPEC-022-CPU-Card-Platform-Contract.md#open-questions-for-the-owner) there |
| Decision records with duplicate, placeholder or no numbers | Settled. Each record has its own number, and the [ADR index](../adr/README.md#former-names) lists the former names |

## Research needed first

Research topics are in the [research backlog](../research/RESEARCH-BACKLOG.md). None of them blocks the documents above.
