---
document: ATX-DESIGN-006
title: Performance Philosophy
type: Design Document
status: Adopted
lifecycle: Adopted
version: 0.1
canonical_owner: ATX-100
---
<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:31e7b16e-47d3-4b32-a718-50a1939fc6cc
-->


# ATX-DESIGN-006: Performance Philosophy

## Purpose

This document defines how Atarix evaluates and applies performance optimizations.

## Principle

Performance is valuable only when it preserves architecture semantics.

Optimizations may reduce latency, memory use, copy cost, or CPU overhead. They must not weaken authority, policy, audit, recovery, human readability, or compatibility behavior.

## Initial Rules

- Acceleration is not authority.
- Cache state is not authority.
- Reachability is not permission.
- Fast paths must preserve slow-path semantics.
- Benchmarks should include correctness and auditability evidence.
