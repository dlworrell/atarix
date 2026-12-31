<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:b6d167cf-9e63-494c-bdd2-ac61e16539ea
-->

# Atarix Documentation

This page is the way into the Atarix documents. It says what Atarix is, what exists today, what is planned, where to start reading, and where a new document belongs.

## What Atarix is

Atarix is a design for a modular workstation and its operating system. CPU cards, the first with a W65C816S, attach to a fabric built in an ECP5 FPGA. A separate supervisor controller handles power, reset and recovery. Software reaches hardware only through services, and each request is checked against explicit capabilities and privilege rings.

## What exists

| Part | State | Where |
|---|---|---|
| Architecture and format specifications | Written, at the status each document gives | [Architecture](#architecture), [Specifications](#specifications) |
| C library for discovery, capabilities, rings, mailboxes, the Boot Information Block and a node simulator | Implemented and tested with `make check` | `src/`, `include/atarix/`, `tests/` |
| ROM monitor for the W65C816 | First milestone builds; it has not run on hardware or in RTL simulation yet | [Monitor](../src/firmware/monitor/README.md) |
| Lookup accelerator RTL (ATX-SPEC-020) | Simulated, checked by a proof and built for the ECP5; not tested on a board | [RTL checks](verification/ATX-SPEC-020-rtl-ci.md) |
| Boards and cards | Not built | [Bench validation plan](hardware/bench-validation-plan-v1.md) |
| Kernel and operating system | Not started | [Operating system architecture](architecture/os-architecture.md) |

## What is planned

- [Roadmap](roadmap/roadmap.md): the hardware revisions, Rev A to Rev E.
- [Architecture backlog](roadmap/architecture-backlog.md): specifications still to be written.
- [Documentation gaps](roadmap/documentation-gaps.md): documents that are missing or disagree.
- [Issues](https://github.com/dlworrell/atarix/issues): work that is ready to start.

## Where to start

Read these in order:

1. [ATX-100](architecture/ATX-100/index.md), the master architecture reference.
2. [Security doctrine](doctrine/ARC-SEC.md), the rules every part follows.
3. [Three fabrics](adr/ADR-0022-three-fabric-architecture.md) and [ring security](adr/ADR-0024-ring-security-model.md), the two decisions that shape the rest.
4. [ATX-SPEC-022](architecture/ATX-SPEC-022-CPU-Card-Platform-Contract.md), what software sees on the first CPU card.

Then continue by subject:

- **Firmware:** [boot sequence](architecture/boot-sequence-v1.md), [Boot Information Block](specifications/boot-information-block-v1.md) and the [monitor](../src/firmware/monitor/README.md).
- **Library code:** [Discovery ROM format](specifications/discovery-rom-format-v1.md), [capability records](specifications/capability-record-format-v1.md) and the [mailbox protocol](specifications/mailbox-protocol-v1.md).
- **Kernel:** [65C816 constraints](architecture/cpu/65c816-kernel-constraints.md) and [Boot Information Block](specifications/boot-information-block-v1.md).
- **FPGA:** [fabric overview](architecture/fabric/fabric-overview.md), [ATX-SPEC-020](architecture/ATX-SPEC-020-Hash-Table-and-Lookup-Acceleration-Model.md) and the [RTL checks](verification/ATX-SPEC-020-rtl-ci.md).
- **Hardware:** [Rev A baseline](hardware/rev-a-hardware-baseline.md) and [CPU card architecture](hardware/cpu-card-architecture-v1.md).
- **Contributing:** [development principles](engineering/ATARIX-DEV-001-development-principles.md), [engineering gate](engineering/Engineering-Gate.md) and [testing strategy](verification/testing-strategy.md).

## Where a new document belongs

Take the first line that fits:

1. It records a decision and the options that were rejected: `docs/adr/`.
2. Code or hardware must match it bit for bit, such as a format, register, identifier or protocol: `docs/specifications/`.
3. It describes a board, card, clock or connector: `docs/hardware/`.
4. It describes how parts of the system fit together, or is a numbered ATX-SPEC model: `docs/architecture/`.
5. It explores a question that is not settled: `docs/research/`. Notes from the `idea-refine` agent skill go here too, not in the `docs/ideas/` folder that the skill suggests.
6. It explains an outside design or past reasoning: `docs/references/`.
7. It says how something is tested, or what a check covers: `docs/verification/`.
8. It says how work is done: `docs/engineering/`.
9. It records a review: `docs/reviews/`. It records plans: `docs/roadmap/`.
10. None of these fits: `docs/needs-review/`, with a line that says what is unclear.

A README that explains one code directory stays beside that code. Do not put documents directly under `docs/`. Add each new document to the index below, or to the [ADR index](adr/README.md); `tools/check-doc-index.py` fails when one is missing. The [taxonomy and style guide](engineering/Documentation-Taxonomy-and-Style-Guide.md) covers names, metadata and status values.

## Index

### Architecture

`docs/architecture/`: How the system is organised and why its parts relate as they do. The numbered ATX-SPEC models stay here, because ATX-100, the engineering gate and the AEMS index refer to them by this path.

- [Chapter 1: Purpose and Scope](architecture/ATX-100/chapters/01-purpose-and-scope.md)
- [Chapter 9: System Layers](architecture/ATX-100/chapters/09-system-layers.md)
- [Chapter 15: Lookup Acceleration](architecture/ATX-100/chapters/15-lookup-acceleration.md)
- [Chapter 20: AEMS and Engineering Gates](architecture/ATX-100/chapters/20-aems-and-engineering-gates.md)
- [ATX-100: Atarix System Architecture](architecture/ATX-100/index.md)
- [ATX-SPEC-001 Security Model](architecture/ATX-SPEC-001-Security-Model.md)
- [ATX-SPEC-002 Authority Model](architecture/ATX-SPEC-002-Authority-Model.md)
- [ATX-SPEC-003 Capability Model](architecture/ATX-SPEC-003-Capability-Model.md)
- [ATX-SPEC-004 Lifecycle Model](architecture/ATX-SPEC-004-Lifecycle-Model.md)
- [ATX-SPEC-005 Mailbox Model](architecture/ATX-SPEC-005-Mailbox-Model.md)
- [ATX-SPEC-006 Object Model](architecture/ATX-SPEC-006-Object-Model.md)
- [ATX-SPEC-007 Namespace Model](architecture/ATX-SPEC-007-Namespace-Model.md)
- [ATX-SPEC-008 Directory Service Model](architecture/ATX-SPEC-008-Directory-Service-Model.md)
- [ATX-SPEC-009 Resource Model](architecture/ATX-SPEC-009-Resource-Model.md)
- [ATX-SPEC-010 Audit Model](architecture/ATX-SPEC-010-Audit-Model.md)
- [ATX-SPEC-011 Error Model](architecture/ATX-SPEC-011-Error-Model.md)
- [ATX-SPEC-012 Versioning Model](architecture/ATX-SPEC-012-Versioning-Model.md) (proposed)
- [ATX-SPEC-013 Policy Model](architecture/ATX-SPEC-013-Policy-Model.md)
- [ATX-SPEC-014 Bootstrap Security Model](architecture/ATX-SPEC-014-Bootstrap-Security-Model.md)
- [ATX-SPEC-015 POSIX Compatibility Model](architecture/ATX-SPEC-015-POSIX-Compatibility-Model.md)
- [ATX-SPEC-016 Supervisor Management Fabric](architecture/ATX-SPEC-016-Supervisor-Management-Fabric.md)
- [ATX-SPEC-017 Storage and Persistence Model](architecture/ATX-SPEC-017-Storage-and-Persistence-Model.md) (proposed)
- [ATX-SPEC-018 Recovery and Reconciliation Model](architecture/ATX-SPEC-018-Recovery-and-Reconciliation-Model.md)
- [ATX-SPEC-019 Service Model](architecture/ATX-SPEC-019-Service-Model.md)
- [ATX-SPEC-020-N1 Hardware Mailbox Integration Notes](architecture/ATX-SPEC-020-Hardware-Mailbox-Integration-Notes.md)
- [ATX-SPEC-020 Hash Table and Lookup Acceleration Model](architecture/ATX-SPEC-020-Hash-Table-and-Lookup-Acceleration-Model.md)
- [ATX-SPEC-021 Memory and Data Movement Model](architecture/ATX-SPEC-021-Memory-and-Data-Movement-Model.md)
- [ATX-SPEC-022 CPU Card Platform Contract (Rev A emulation profile)](architecture/ATX-SPEC-022-CPU-Card-Platform-Contract.md)
- [ATX-SPEC-023 Multi-CPU Card Architecture](architecture/ATX-SPEC-023-Multi-CPU-Card-Architecture.md)
- [ATX-SPEC-090: Atarix Engineering Management System](architecture/ATX-SPEC-090-Atarix-Engineering-Management-System.md)
- [ATX-SPEC-091: Requirements and Traceability Model](architecture/ATX-SPEC-091-Requirements-and-Traceability-Model.md)
- [ATX-SPEC-092: Engineering Release and Configuration Management](architecture/ATX-SPEC-092-Engineering-Release-and-Configuration-Management.md)
- [Atarix Address Space Architecture](architecture/address-space-architecture.md)
- [Atarix Architecture Review Checklist](architecture/architecture-review-checklist.md)
- [Boot Firmware and BIOS Architecture v1](architecture/boot-firmware-architecture-v1.md) (superseded by Boot Sequence v1)
- [Atarix Boot Sequence v1](architecture/boot-sequence-v1.md)
- [Atarix Capability Model](architecture/capability-model.md) (superseded by ATX-SPEC-003)
- [65C816 Constraints on the Kernel](architecture/cpu/65c816-kernel-constraints.md)
- [Fabric Overview](architecture/fabric/fabric-overview.md)
- [Atarix Core Doctrines](architecture/core-doctrines.md)
- [Atarix Design Principles](architecture/design-principles.md)
- [Atarix Architecture Design Document](architecture/design.md)
- [Atarix Directory Service Architecture](architecture/directory-service.md) (superseded by ATX-SPEC-008)
- [Discovery ROM and Slot Architecture v1](architecture/discovery-rom-and-slot-architecture-v1.md)
- [Fabric Service Model v1](architecture/fabric-service-model-v1.md) (superseded by ATX-SPEC-019)
- [FPGA Instrumentation and Testbench Services v1](architecture/fpga-instrumentation-testbench-services-v1.md)
- [Atarix Management Anomaly Detection v1](architecture/management-anomaly-detection-v1.md)
- [Atarix Namespace Model](architecture/namespace-model.md) (superseded by ATX-SPEC-007)
- [Atarix Object Model](architecture/object-model.md) (superseded by ATX-SPEC-006)
- [Atarix Operating System Architecture](architecture/os-architecture.md)
- [Atarix Architectural Pillars](architecture/pillars.md)
- [Atarix Routing and Message Transport Design Notes](architecture/routing-design-notes.md)
- [Atarix Security Architecture](architecture/security.md)
- [Atarix Service Model](architecture/service-model.md) (superseded by ATX-SPEC-019)
- [Atarix Software Architecture](architecture/software.md)
- [Atarix Timing and Observability Architecture v1](architecture/timing-observability-v1.md)

### Specifications

`docs/specifications/`: Exact formats, registers, identifiers and protocols that code or hardware must match.

- [Atarix ABI v1](specifications/abi-v1.md)
- [BIOS API v1](specifications/bios-api-v1.md)
- [Atarix Boot Information Block v1](specifications/boot-information-block-v1.md)
- [Capability Record Format v1](specifications/capability-record-format-v1.md)
- [Card Health Model v1](specifications/card-health-model-v1.md)
- [Atarix Card Identity EEPROM](specifications/card-identity-eeprom.md) (superseded by Identity EEPROM v1)
- [CPU Observability Contract v1](specifications/cpu-observability-contract-v1.md)
- [Data Model and Endianness v1](specifications/data-model-and-endianness-v1.md)
- [Atarix Data Model and Endianness](specifications/data-model-and-endianness.md) (superseded by Data Model and Endianness v1)
- [Atarix Diagnostic Access v1](specifications/diagnostic-access-v1.md)
- [Discovery ROM Format v1](specifications/discovery-rom-format-v1.md)
- [Atarix Discovery ROM Format](specifications/discovery-rom-format.md) (superseded by Discovery ROM Format v1)
- [Atarix DMA Engine v1](specifications/dma-engine-v1.md)
- [Identity EEPROM v1](specifications/identity-eeprom-v1.md)
- [Atarix Interrupt Architecture v1](specifications/interrupt-architecture-v1.md)
- [Atarix Mailbox Protocol v1](specifications/mailbox-protocol-v1.md)
- [Atarix Memory Map](specifications/memory-map.md) (superseded in part by ATX-SPEC-022)
- [Atarix Netboot and NTP Boot Services v1](specifications/netboot-ntp-v1.md)
- [Operation ID Registry v1](specifications/operation-id-registry-v1.md)
- [Atarix Register Map v1](specifications/register-map-v1.md) (superseded in part by ATX-SPEC-022)
- [Resource Type Registry v1](specifications/resource-type-registry-v1.md)
- [Service Directory Format v1](specifications/service-directory-format-v1.md)
- [Service ID Registry v1](specifications/service-id-registry-v1.md)
- [Supervisor Observability Contract v1](specifications/supervisor-observability-contract-v1.md)
- [Atarix System Specification v1](specifications/system-spec-v1.md)
- [Trust Model v1](specifications/trust-model-v1.md)

### Hardware

`docs/hardware/`: Cards, backplane, clocks, the FPGA fabric and bench validation.

- [Atarix Backplane Specification](hardware/backplane-spec.md)
- [Hardware Bench Validation Plan v1](hardware/bench-validation-plan-v1.md)
- [Atarix Bus Architecture](hardware/bus-architecture.md)
- [Atarix Clock and Reset Specification](hardware/clock-reset-spec.md)
- [Atarix CPU Card Architecture v1](hardware/cpu-card-architecture-v1.md)
- [Atarix CPU Card Specification](hardware/cpu-card-spec.md) (superseded by CPU Card Architecture v1)
- [CPU-Local DMA Memory Architecture v1](hardware/cpu-local-dma-memory-v1.md)
- [Fabric Controller Architecture v1](hardware/fabric-controller-architecture-v1.md)
- [Atarix FPGA Fabric Architecture](hardware/fpga-fabric.md) (superseded by Fabric Controller Architecture v1)
- [Atarix Hardware Architecture](hardware/hardware.md)
- [Atarix Rev A Hardware Baseline](hardware/rev-a-hardware-baseline.md)
- [Atarix Supervisor Card Architecture v1](hardware/supervisor-card-v1.md)
- [ULX3S Backplane Fabric Controller](hardware/ulx3s-backplane-controller.md)

### Design

`docs/design/`: Principles behind the architecture.

- [ATX-DESIGN-001: Architectural Philosophy](design/ATX-DESIGN-001-Architectural-Philosophy.md)
- [ATX-DESIGN-002: Architectural Invariants](design/ATX-DESIGN-002-Architectural-Invariants.md)
- [ATX-DESIGN-003: Engineering Principles](design/ATX-DESIGN-003-Engineering-Principles.md)
- [ATX-DESIGN-004: Human Factors and Readability](design/ATX-DESIGN-004-Human-Factors-and-Readability.md)
- [ATX-DESIGN-005: Evolution Strategy](design/ATX-DESIGN-005-Evolution-Strategy.md)
- [ATX-DESIGN-006: Performance Philosophy](design/ATX-DESIGN-006-Performance-Philosophy.md)
- [ATX-DESIGN-007: Security Philosophy](design/ATX-DESIGN-007-Security-Philosophy.md)

### Doctrine

`docs/doctrine/`: The security and review rules every change is checked against.

- [Atarix Architecture Review Doctrine](doctrine/ARC-REVIEW.md)
- [Atarix Security Doctrine](doctrine/ARC-SEC.md)

### Decisions

`docs/adr/`: Architecture decision records. The list is in the [ADR index](adr/README.md).

### Research

`docs/research/`: Open questions and findings. Research does not decide architecture by itself.

- [Research Summary: Optimal Bounds for Open Addressing Without Reordering](research/hashing/krapivin-2025-open-addressing-summary.md)
- [Atarix Research Backlog](research/RESEARCH-BACKLOG.md)

### References

`docs/references/`: Background: outside designs that influenced Atarix, and how the design came about.

- [Atarix Design Rationale History v1](references/design-rationale-history-v1.md)
- [NuBus and UPA Architectural Influences](references/nubus-upa-influences-v1.md)
- [Vega816 Hardware Migration Analysis](references/vega816-analysis.md)

### Engineering

`docs/engineering/`: How work is done here: process, standards, tools and generated reports.

- [AES SEC 001 Waiver Log](engineering/AES-SEC-001-waivers.md)
- [Atarix-DEV-001: Development Principles](engineering/ATARIX-DEV-001-development-principles.md)
- [Atarix Closure-Based Development Cycle](engineering/closure-development-cycle.md)
- [Atarix Development Philosophy](engineering/development-philosophy.md) (historical)
- [Documentation Taxonomy and Style Guide](engineering/Documentation-Taxonomy-and-Style-Guide.md)
- [Engineering Gate](engineering/Engineering-Gate.md)
- [Integration branch retention and recovery](engineering/fitment-branch-retention.md)
- [GitHub Project Organization v1](engineering/github-project-organization-v1.md)
- [GNU Development Tools Setup](engineering/gnu-dev-tools-setup.md)
- [Document authority census (generated)](engineering/reports/document-authority-census.md)
- [Generated report pull-request publication: rejection and recovery](engineering/reports/publisher-pr-publication-2026-10-26.md)
- [Secure C/C++ Profile](engineering/SECURE-C-CXX.md)
- [Toolchain and Build Strategy v1](engineering/toolchain-and-build-strategy-v1.md)
- [Atarix Toolchain Strategy](engineering/toolchain.md) (superseded by Toolchain and Build Strategy v1)

### Verification

`docs/verification/`: How Atarix is tested and what each check covers.

- [ATX-SPEC-020 RTL CI](verification/ATX-SPEC-020-rtl-ci.md)
- [CPU Test Suite Integration v1](verification/cpu-test-suite-integration-v1.md)
- [Atarix Ring Security Test Plan](verification/ring-security-test-plan.md)
- [Atarix Testing Strategy](verification/testing-strategy.md)

### Reviews

`docs/reviews/`: Records of finished architecture reviews, and the template for new ones.

- [ATX-SPEC-015 Reconciliation Review](reviews/ATX-SPEC-015-Reconciliation-Review.md)
- [Architecture Review 001](reviews/architecture-review-001.md)
- [Architecture Review 002](reviews/Architecture-Review-002.md)
- [Architecture Review 003](reviews/Architecture-Review-003.md)
- [Architecture Review 004](reviews/Architecture-Review-004.md)
- [Atarix Architecture Review Template](reviews/architecture-review-template.md)
- [Capability Sprint 1 Review](reviews/capability-sprint-1-review.md)

### Roadmap

`docs/roadmap/`: Plans, gaps, and records of repository cleanup.

- [Atarix Architecture Backlog](roadmap/architecture-backlog.md)
- [Atarix Project Zero Inventory](roadmap/atarix-project-zero-inventory.md)
- [Documentation Gaps](roadmap/documentation-gaps.md)
- [Atarix Document Authority Migration Audit](roadmap/document-authority-migration-audit.md)
- [Repository Extraction Plan](roadmap/repository-extraction-plan.md) (historical)
- [Atarix Roadmap](roadmap/roadmap.md)
- [Atarix Specification Roadmap](roadmap/specification-roadmap.md)

### Evidence

`docs/evidence/`: Captured output that tests compare against.

- [Boot Information Block emulator capture](evidence/atx-bib-001/emulator-capture-v1.txt)

### Needs review

`docs/needs-review/`: Documents without a settled purpose. Nothing should stay here for long.

- [Unidentified note: test-write.md](needs-review/test-write.md)
