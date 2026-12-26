---
document: ATX-SPEC-090
title: Atarix Engineering Management System
type: Specification
status: Adopted
lifecycle: Adopted
version: 0.1
canonical_owner: ATX-100
---
<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:2226806c-5b28-46c8-b45a-a40786121238
-->


# ATX-SPEC-090: Atarix Engineering Management System

## Purpose

This specification defines AEMS, the Atarix Engineering Management System.

AEMS manages repository-native engineering data, including specifications, design documents, architecture reviews, issues, implementation references, tests, engineering gates, releases, and generated documentation.

## Initial Scope

AEMS SHALL support:

- Document discovery
- Metadata parsing
- Document lifecycle validation
- Specification registry generation
- Dependency graph validation
- Traceability graph validation
- Engineering Gate integration
- Documentation book building

## Non-Goals For v0.1

AEMS v0.1 does not own GitHub Projects synchronization, release publication, or generated PDF production.

## Relationship To ATX-100

AEMS supports ATX-100 by generating document maps, dependency graphs, traceability matrices, and release evidence appendices.

## Related decision: evidence index

[ADR-AEMS-SQLite-Evidence-Index](../adr/ADR-AEMS-SQLite-Evidence-Index.md) was accepted on 2026-11-01 as direction only. It adopts SQLite as a disposable, rebuildable query index over retained evidence. Git history, manifests and retained CI evidence stay authoritative. Nothing in this specification depends on the index until the ADR's criteria are met.
