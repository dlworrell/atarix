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

New records take the next free number after the highest one in the list below. Numbers 0004 to 0008 were never used and stay unused.

## Index

Numbered records:

- [ADR-0000: Catylist Code of Conduct (Ring 0)](ADR-0000-catylist-code-of-conduct.md)
- [ADR-0001 Fabric-Centric Architecture](ADR-0001-fabric-centric-architecture.md)
- [ADR-0001: ULX3S LFE5U-85F Selection](ADR-0001-ulx3s-selection.md)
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
- [ADR-00X: Capability Evaluation Model](ADR-00X-capability-evaluation-model.md)
- [ADR-00Y: Service-Oriented Resource Access](ADR-00Y-service-oriented-resource-access.md)
- [ADR-00Z: Core Architectural Doctrines](ADR-00Z-core-architectural-doctrines.md)

Two records carry ADR-0001 and three carry a placeholder (00X, 00Y, 00Z). They keep those names until the owner assigns numbers; see `docs/roadmap/documentation-gaps.md`.

Records without a number:

- [ADR: Discoverable, Observable, Testable, Instrumentable, Recoverable](../ADR-DISCOVERABLE-OBSERVABLE-TESTABLE-INSTRUMENTABLE-RECOVERABLE.md)
- [ADR: Identity, Trust, and Capability Separation](../ADR-IDENTITY-TRUST-CAPABILITY-SEPARATION.md)
- [ADR: Ring Security Model](../ADR-RING-SECURITY-MODEL.md)
- [ADR: SQLite as the AEMS Engineering Evidence Index](../architecture/ADR-AEMS-SQLite-Evidence-Index.md)
- [ADR: Three Fabric Architecture](../ADR-THREE-FABRIC-ARCHITECTURE.md)
