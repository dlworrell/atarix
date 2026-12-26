---
document: ATX-ENG-DOC-001
title: Documentation Taxonomy and Style Guide
type: Engineering Guide
status: Adopted
lifecycle: Adopted
version: 0.1
canonical_owner: ATX-100
---
<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:4d35c66f-2adc-47b8-b9ce-bc20c45ca72f
-->


# Documentation Taxonomy and Style Guide

## Purpose

This guide defines the initial documentation taxonomy, naming conventions, and lifecycle rules for Atarix documentation.

## Document Classes

Atarix uses these document classes:

- ATX-100: Master architecture reference.
- ATX-DESIGN: Design philosophy and guiding principles.
- ATX-SPEC: Normative architecture and implementation requirements.
- ATX-REVIEW: Architecture review records and reconciliation findings.
- ATX-ENG: Engineering process, gate, tooling, and release documentation.
- Archive: Historical frozen documents retained for traceability.

## Location

The [documentation index](../README.md#where-a-new-document-belongs) says which directory a document belongs in. Every document is listed in that index or in the [ADR index](../adr/README.md).

## Lifecycle States

Documents may use these lifecycle states:

```text
Concept
Reviewed
Adopted
Verified
Integrated
Archived
```

## Metadata

Every major document SHOULD include a YAML front matter block with:

- document
- title
- type
- status
- lifecycle
- version
- canonical_owner

## Generated Material

Generated material belongs under docs/generated or an AEMS output directory.

Generated material must identify its source command and input files.

## Archival Rule

Superseded documents are not deleted. They are archived and linked to their canonical successor.
