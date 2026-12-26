<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:7e9a4193-95ea-4f01-a02b-1aec2a52c54c
-->

# Architecture Decision Records

ADR documents capture significant architectural decisions.

## Required Sections

- Title
- Status
- Date
- Context
- Decision
- Evidence
- Alternatives Considered
- Consequences
- Future Revisions

## Engineering Rule

Major architectural decisions should be supported by evidence whenever practical.

Measure first. Decide second. Document always.

## Numbering

ADR-0000 is reserved for the Catylist Code of Conduct (ring 0): [ADR-0000](ADR-0000-catylist-code-of-conduct.md).

### The ADR-0000 conformance check

ADR-0000 is the standard local text from Catylist ADR-0000. It is not amended here: only its `Code version` line changes, after a Catylist amendment. This note therefore says where its consequence "Conformance with the Code is a required check on this repository" stands.

- **What the check is.** Catylist ADR-0000 §4 makes Code conformance a required status check in every governed repository's ruleset. AEMS implements it as the reusable `catylist-code-conformance` workflow: deterministic checks, such as ADR-0000 being present and pinned, the `ADR:` line and commit signatures, plus the AEMS AI enforcer prompt. It is trialled on `ruleset-sandbox` before it can block (Catylist ADR-0000, follow-up work item 1).
- **Where it stands here.** That workflow has not been published yet. It is not in this repository's workflows or among its required status checks, so nothing on this repository runs it. The pull request template's `ADR:` line supports review but is not a check.
- **Until it is required.** Code Laws 1, 2 and 6 are upheld on this repository by review only, as the Consequences of Catylist ADR-0000 state. Adding the check to this repository's ruleset is the per-repository change that follow-up item 1 describes. It needs the owner, because rulesets are repository settings.

New records take the next free number after the highest one in the list below. Numbers 0004 to 0008 were never used and stay unused. A record keeps its number when it is superseded or rejected.

## Index

- [ADR-0000: Catylist Code of Conduct (Ring 0)](ADR-0000-catylist-code-of-conduct.md)
- [ADR-0001 Fabric-Centric Architecture](ADR-0001-fabric-centric-architecture.md)
- [ADR-0002: RP2350 Supervisor Selection](ADR-0002-rp2350-selection.md)
- [ADR-0003: Local CPU Bus](ADR-0003-local-cpu-bus.md)
- [ADR-0009: Observability First](ADR-0009-observability-first.md)
- [ADR-0010: Evidence-Based Engineering](ADR-0010-evidence-based-engineering.md)
- [ADR-0011: Little-Endian Data Model](ADR-0011-little-endian-data-model.md)
- [ADR-0012: Abstraction and Compatibility](ADR-0012-abstraction-and-compatibility.md)
- [ADR-0013: Resource-Oriented Architecture](ADR-0013-resource-oriented-architecture.md)
- [ADR-0014: Testing and Verification Strategy](ADR-0014-testing-and-verification-strategy.md)
- [ADR-0015: Consume the Catylist, AES, and AEMS Authority Chain](ADR-0015-consume-catylist-aes-aems-authority-chain.md)
- [ADR-0016: Emulate the CPU Card with a MAME Machine Driver](ADR-0016-cpu-card-emulation-with-mame.md)
- [ADR-0017: Multi-CPU Cards with Private Memory, Using NuBus Bus Mechanisms](ADR-0017-multi-cpu-private-memory-and-nubus-mechanisms.md)
- [ADR-0018: Retire MAME and QEMU; Simulate the Hardware as RTL](ADR-0018-retire-mame-and-qemu-for-rtl-simulation.md)
- [ADR-0019: Lookup Accelerator Interface Contract](ADR-0019-lookup-accelerator-interface-contract.md)
- [ADR-0020: ULX3S LFE5U-85F Selection](ADR-0020-ulx3s-selection.md)
- [ADR-0021: Identity, Trust, and Capability Separation](ADR-0021-identity-trust-capability-separation.md)
- [ADR-0022: Three Fabric Architecture](ADR-0022-three-fabric-architecture.md)
- [ADR-0023: Discoverable, Observable, Testable, Instrumentable, Recoverable](ADR-0023-discoverable-observable-testable-instrumentable-recoverable.md)
- [ADR-0024: Ring Security Model](ADR-0024-ring-security-model.md)
- [ADR-0025: Capability Evaluation Model](ADR-0025-capability-evaluation-model.md)
- [ADR-0026: Service-Oriented Resource Access](ADR-0026-service-oriented-resource-access.md)
- [ADR-0027: Core Architectural Doctrines](ADR-0027-core-architectural-doctrines.md)
- [ADR-0028: SQLite as the AEMS Engineering Evidence Index](ADR-0028-aems-sqlite-evidence-index.md)

## Former names

On 2026-12-26 nine records received a number, in date order. Before that, two records used ADR-0001, three used a placeholder and five had no number. Fabric-Centric Architecture keeps ADR-0001. Older reviews and commits use the names on the left. The later numbers do not mean that these decisions are recent.

| Former name | Now |
|---|---|
| `ADR-0001-ulx3s-selection` | [ADR-0020](ADR-0020-ulx3s-selection.md) |
| `ADR-IDENTITY-TRUST-CAPABILITY-SEPARATION` | [ADR-0021](ADR-0021-identity-trust-capability-separation.md) |
| `ADR-THREE-FABRIC-ARCHITECTURE` | [ADR-0022](ADR-0022-three-fabric-architecture.md) |
| `ADR-DISCOVERABLE-OBSERVABLE-TESTABLE-INSTRUMENTABLE-RECOVERABLE` | [ADR-0023](ADR-0023-discoverable-observable-testable-instrumentable-recoverable.md) |
| `ADR-RING-SECURITY-MODEL` | [ADR-0024](ADR-0024-ring-security-model.md) |
| `ADR-00X-capability-evaluation-model` | [ADR-0025](ADR-0025-capability-evaluation-model.md) |
| `ADR-00Y-service-oriented-resource-access` | [ADR-0026](ADR-0026-service-oriented-resource-access.md) |
| `ADR-00Z-core-architectural-doctrines` | [ADR-0027](ADR-0027-core-architectural-doctrines.md) |
| `ADR-AEMS-SQLite-Evidence-Index` | [ADR-0028](ADR-0028-aems-sqlite-evidence-index.md) |
