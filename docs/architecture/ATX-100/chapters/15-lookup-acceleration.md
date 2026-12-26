---
document: ATX-100-CH15
title: Lookup Acceleration
type: Architecture Chapter
status: Adopted
lifecycle: Adopted
version: 0.1
canonical_owner: ATX-100
related:
  - ATX-SPEC-020
implements:
  - include/atarix/index.h
  - rtl/atarix/atx_spec_020_accelerator.v
verified_by:
  - atx_spec_020_accelerator_ci_tb
  - atx_spec_020_modules_tb
  - atx_spec_020_contract_tb
  - atx_spec_020_random_tb
---
<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:e1324045-8d2d-483b-a739-dc83aba1eb31
-->


# Chapter 15: Lookup Acceleration

## Principle

Lookup acceleration is not authority.

Atarix uses accelerated lookup structures to reduce latency, memory movement, cache misses, synchronization cost, and search cost. These structures may accelerate discovery, filtering, routing, indexing, or selection.

They do not grant permission.

## Canonical Rule

A lookup result identifies a candidate target. It does not authorize access to that target.

Authority still derives from:

- Capability state.
- Policy state.
- Native object state.
- Lifecycle state.
- Recovery state.
- Audit rules.

## Human-Readable Projection

Every accelerated structure must provide an explainable projection suitable for audit and debugging.

Examples:

```text
Runtime hash table -> registry view
Compressed index -> ordered generation window
Bitmap query -> explicit result set
Membership filter -> precheck explanation
```

## Audit Window Requirement

Every accelerated lookup must be reconstructable inside a bounded audit window.

An audit window should answer:

- Who requested the lookup?
- What key was used?
- Which structure was used?
- What version and generation were involved?
- What candidate was returned?
- What authority check followed?
- What policy decision followed?

## Hardware Acceleration

ATX-SPEC-020 defines an initial RTL-backed lookup acceleration path.

The implementation includes SIMD-style control byte probing, scalar comparison reference behavior, Krapivin-style stepping, Elias-Fano-style decoding, and hardware audit-window support.

The RTL simulation suites exercise selected behavior and a scalar-vs-SIMD
gain proxy. They do not establish full ATX-SPEC-020 conformance or physical
hardware performance.

[Architecture Review 004, Finding 006](../../../reviews/Architecture-Review-004.md#finding-006-atx-spec-020-accelerator-ignores-the-expected-generation)
recorded that the accelerator accepted an expected generation without checking
it. It now refuses a query whose pinned generation differs from the table's, as
[ADR-0019](../../../adr/ADR-0019-lookup-accelerator-interface-contract.md)
proposes. A fingerprint match is still only a candidate: confirming it against
the authoritative key is not implemented. See the
[hardware mailbox integration notes](../../ATX-SPEC-020-Hardware-Mailbox-Integration-Notes.md)
for the implementation references and retained review checklist.

## Relationship To ATX-SPEC-020

This chapter owns the stable architectural explanation of lookup acceleration.

ATX-SPEC-020 remains responsible for detailed payload definitions, RTL module interfaces, simulation behavior, and verification evidence.
