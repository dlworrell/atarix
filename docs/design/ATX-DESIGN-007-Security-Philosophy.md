---
document: ATX-DESIGN-007
title: Security Philosophy
type: Design Document
status: Adopted
lifecycle: Adopted
version: 0.1
canonical_owner: ATX-100
---
<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:dd1e12e9-a49a-47b0-9d45-f3615cc04ec8
-->


# ATX-DESIGN-007: Security Philosophy

## Purpose

This document defines the security philosophy behind Atarix.

## Principle

Atarix is deny-by-default and capability-oriented.

Names, handles, addresses, descriptors, cache entries, and lookup results may identify or accelerate access. They do not grant authority.

## Initial Security Rules

- Authority must be explicit.
- Capability checks must precede protected operations.
- Policy may further restrict capability-derived authority.
- Hardware may accelerate validation but may not bypass validation.
- Compatibility personalities must map foreign authority models into native Atarix authority rules.
