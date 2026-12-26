<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:836f5dd0-ef3d-4368-94bf-0db0dc1dcdcd
-->

# ATX-SPEC-012 Versioning Model

## Status

Proposed v0.1

## Purpose

This document defines how Atarix states the version of a format, a record, an interface or a component, and what a reader does when it meets a version it does not know.

It covers wire formats, object schemas, capability, directory, resource, policy, audit and error records, firmware, services, storage formats, and systems whose parts have different versions.

## Core Rule

```text
Version uncertainty must be explicit.
```

A reader never guesses. It knows the version, it applies a written compatibility rule, or it reports that the version is unsupported.

## Relationship To Other Specifications

This specification depends on:

- ATX-SPEC-001 Security Model
- ATX-SPEC-004 Lifecycle Model
- ATX-SPEC-005 Mailbox Model
- ATX-SPEC-006 Object Model
- ATX-SPEC-010 Audit Model
- ATX-SPEC-011 Error Model

This specification informs:

- ATX-SPEC-003 Capability Model
- ATX-SPEC-007 Namespace Model
- ATX-SPEC-008 Directory Service Model
- ATX-SPEC-009 Resource Model
- ATX-SPEC-013 Policy Model
- ATX-SPEC-014 Bootstrap Security Model
- ATX-SPEC-017 Storage and Persistence Model
- ATX-SPEC-018 Recovery and Reconciliation Model
- ATX-SPEC-019 Service Model
- ATX-SPEC-092 Engineering Release and Configuration Management

The [data model](../specifications/data-model-and-endianness-v1.md) sets field widths and the default for reserved fields. This specification adds to its version rules and does not change them.

## Terms

| Term | Meaning |
|---|---|
| Version | Says which rules describe the bytes or the interface |
| Major version | Changes when an older reader could misread the data |
| Minor version | Changes when something is added that an older reader can safely ignore |
| Generation | Counts changes to the content of one thing, under the same rules |
| Revision | Identifies a build of hardware, firmware or a tool. It says nothing about compatibility |
| Mandatory | The reader must understand it or reject the whole object |
| Optional | The reader may skip it |

Version, generation and revision are separate fields. A reader does not use one in place of another. For example, a table with generation 40 may still use format version 1.0.

A version is not authority. A newer version does not make data more trusted, and neither does a matching one.

## Stating A Version

1. Every format, record and interface that crosses a component boundary, or is stored, has a version.
2. The version is in the object itself, or is fixed by its parent. A record without a version field says in its specification which parent sets its version.
3. A new format uses a u16 major and a u16 minor version, in that order, before any field whose meaning depends on them.
4. A small fixed record may use one u16 version instead. It then has no minor versions: every change is a major change.
5. A format may use its magic value or a type byte as the version. Every change then needs a new value.
6. Version zero is not valid. A reader treats it as unknown.
7. The position, width and byte order of the magic and version fields never change, in any version.
8. A format that can grow also carries its total length, and each record in it carries its own length.

## What Is A Major Or A Minor Change

| Change | Kind |
|---|---|
| Change the meaning, width, offset, unit or byte order of a field | Major |
| Remove a field or a record that a reader may need | Major |
| Add a record or field that a reader must understand | Major, or minor if the format can mark it mandatory |
| Accept a value that older readers reject | Major, unless the format says older readers reject only that item |
| Change a checksum algorithm or what it covers | Major |
| Add an optional record | Minor |
| Add fields at the end of a record that has a length | Minor |
| Give a meaning to a reserved field that older readers ignore | Minor, if ignoring it is safe |
| Give a meaning to a reserved field or flag that older readers reject | Major |
| Correct the text without changing accepted data | None |

If it is not clear that an older reader can safely ignore a change, the change is major.

A change that adds or relaxes authority is always major or mandatory. An older reader must not skip a restriction.

## What A Reader Does

| Case | Action |
|---|---|
| Known major version, known minor version | Read it |
| Unknown major version | Reject the object. Interpret nothing after the version field, except a length used to skip the object where the parent format allows that |
| Known major version, greater minor version | Read the parts it knows. Skip the unknown optional parts. Reject the object if any unknown part is mandatory |
| Known major version, smaller minor version | Read it. Treat the parts that version lacks as absent, not as zero |
| Version zero or missing | Treat it as an unknown major version |
| Unknown optional record or field | Skip it by its length |
| Unknown mandatory record or field | Reject the whole object |
| Item with no mandatory or optional mark | Follow the rule in the format's specification. If there is no rule, treat it as mandatory |
| Nonzero reserved field | Ignore it, unless the format says to reject it |

A reader checks lengths and bounds before it skips anything. Skipping is not a reason to leave out a check.

A reader checks the version before the checksum only when the checksum depends on the version. In both orders, a failure of either rejects the object.

A reader that rejects a version returns an error of its own for it, not a general parse error. It records the version it found and the versions it supports, as ATX-SPEC-011 and ATX-SPEC-010 require.

### Authority-bearing data

When the data decides who may do what, the reader fails closed on an unknown major version and on any unknown mandatory part. It does not fall back to an older reading, to a default, or to a cached copy whose validity is unknown.

A specification may allow a restricted reading for diagnosis or recovery. Such a reading grants nothing.

### Copying

A component that forwards or stores an object that it does not fully understand copies every byte unchanged, or refuses it. It does not drop the unknown parts, because the next reader would then see an object that looks complete.

## What A Writer Does

- It writes the lowest minor version that covers what it wrote.
- It sets reserved fields to zero.
- It never writes a mandatory part under a minor version that older readers would accept without rejecting that part.
- It does not write a version that it cannot itself read back.

## Agreeing On A Version

Two components that talk to each other find a common version before the first request that needs it.

1. The caller asks which versions the provider supports. The provider answers with one or more major versions, and the highest minor version of each.
2. The caller picks the highest major version that both know, and the lower of the two minor versions.
3. If there is no common major version, the caller reports that the version is unsupported. It does not try a request to see what happens.
4. The chosen version holds for the session. It is agreed again after either side restarts, or after a new provider takes over.

The answer is information, not proof. A provider that says it supports a version still has its replies checked.

Choosing a lower version than both sides support is a downgrade. It is allowed only when policy allows it, and it is audited. This stops an attacker on the path from forcing an older and weaker version without anyone seeing it.

Mailbox v1 has VERSION_QUERY and VERSION_REPLY message types, but no payload is defined for the reply. That payload is future work below.

## Rules For Each Kind Of Object

| Object | Where its version is | Unknown major version |
|---|---|---|
| Wire message | Magic, or a header field | Reject the message before dispatch |
| Object schema | The object's metadata, required by ATX-SPEC-006 | The object may be listed, not operated on |
| Capability record | The record or its parent table | The capability is not valid |
| Directory binding | The directory header | Lookup reports an unsupported version |
| Resource record | The record or its parent table | No new allocation. Existing use follows policy |
| Policy record | The record, required by ATX-SPEC-013 | Deny |
| Audit record | The record, required by ATX-SPEC-010 | Keep the bytes, mark the record as not decoded, and record the event |
| Error record | The record | Keep the bytes. Treat the severity as UNKNOWN |
| Firmware | Its manifest | Do not start it. ATX-SPEC-014 allows only restricted recovery |
| Service interface | Its directory entry | Do not bind |
| Stored object | The object header | Do not mount for writing. Quarantine or open read-only by policy (ATX-SPEC-017) |

Audit and error records are never thrown away because their version is unknown. They may be the only evidence of a fault.

### Firmware and services

A service has an interface version, as major, minor and patch, and an implementation revision. Clients depend on the interface version only. The patch number marks a correction that no client can depend on, so it does not take part in compatibility.

Firmware has a revision, and a list of the formats and interfaces that it reads and writes, with their versions. Compatibility is decided from that list, not from the firmware revision.

### Migration

Rewriting data in a new version is an explicit operation. It needs authority over the object, it is audited, and the old copy stays readable until the new one has been verified. Reading an object never rewrites it as a side effect.

A migration does not widen a capability, a policy or an owner. If the new version needs a value that the old one lacks, the migration chooses the more restrictive value or stops.

## Mixed Versions

Cards, firmware, services and stored data will not all be updated together. So:

- A component keeps reading the major version before its current one until a release record says otherwise.
- An upgrade goes in this order: first the readers learn the new version, then the writers start to use it.
- A rollback works only while no writer has used the new version. After that, it needs a migration.
- One component with an unsupported version does not stop the system. The parts that depend on it are marked degraded, and the reason is reported.
- The supervisor and the ROM read only the few formats they need, so that recovery does not depend on the newest version of anything.

## How The Existing Formats Comply

This table was checked against the specifications and the C headers and readers in this repository.

| Format | Version | Agrees with this model |
|---|---|---|
| [Boot Information Block](../specifications/boot-information-block-v1.md) | u16 major, u16 minor | Yes, with exception 1 |
| [Discovery image](../specifications/discovery-rom-format-v1.md) | u16 major, u16 minor. Each record also has its own u16 version | Yes, with exception 2 |
| [Service directory](../specifications/service-directory-format-v1.md) | u16 major, u16 minor | Yes. No reader exists yet |
| [Identity EEPROM](../specifications/identity-eeprom-v1.md) | One u16 version | Yes, with exception 3 |
| Memory descriptor (`include/atarix/memory.h`) | One u16 version | Yes. The reader rejects every value but 1 |
| [Mailbox v1](../specifications/mailbox-protocol-v1.md) | The magic value | Yes, by the magic rule. A new type is a minor change, because a receiver rejects only that message |
| Index query and reply (`include/atarix/index.h`) | None. The mailbox message type sets it | Yes, through the parent. A changed payload needs a new message type |
| [DMA descriptors](../specifications/dma-engine-v1.md) | A type byte | Yes, by the type rule |
| [Capability record](../specifications/capability-record-format-v1.md) | None | No. Exception 4 |
| [Register map](../specifications/register-map-v1.md) | Fabric Version register at `+00` | In part. Exception 5 |
| [ABI v1](../specifications/abi-v1.md) | One u16 version | Yes |

Exceptions:

1. **Boot Information Block flags.** Its section 16 lets a minor version add optional flags. Its validation rules and its reader reject every unknown header or record flag. The two do not fit: a 1.0 reader rejects a block that uses such a flag. Until the format is revised, a new flag needs a new major version. The reader also accepts only a 64-byte header, so the header cannot grow in a minor version.
2. **Discovery records have no mandatory mark.** A reader skips every unknown record type. That is safe while discovery data grants no authority. A record that a reader must understand needs a new major version. The parser stores each record's own version and does not check it, so a user of the discovery database must check it.
3. **Identity EEPROM extension blocks.** The format allows compatible additions in reserved space with no minor version to announce them. An extension therefore has to carry its own magic and version.
4. **Capability record.** The 56-byte record has no version and no parent that sets one. It is safe today, because the record exists only in memory inside one build. Before it is stored or sent, it needs a versioned container or a version field.
5. **Fabric Version register.** The register is 8 bits wide, and no document says how it holds a major and a minor version.

## Audit

These events are audited:

```text
Unsupported version rejected
Unknown mandatory part rejected
Version downgrade allowed or refused
Migration started, completed or failed
Record kept but not decoded
```

## Required Tests

Each reader of a versioned format has tests that show:

```text
Unknown major version rejected
Version zero rejected
Greater minor version with only optional additions accepted
Unknown mandatory part rejected, where the format can mark one
Unknown optional part skipped, and the next record still read
Truncated or oversized unknown part rejected
Unsupported version reported as its own error
```

## Required Future Work

- Define the VERSION_REPLY payload for the mailbox.
- Give the capability record a version before it is stored or sent (exception 4).
- Resolve the Boot Information Block flag rule (exception 1).
- Define the encoding of the Fabric Version register (exception 5).
- Give each discovery record version a check at its point of use (exception 2).

## Summary

A version says which rules apply. A reader that does not know the rules says so and stops, and a reader that knows part of them uses only what it can prove it understands.
