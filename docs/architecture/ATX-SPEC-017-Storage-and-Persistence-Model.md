<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:68f613ff-da91-4819-8d10-b0965610bb97
-->

# ATX-SPEC-017 Storage and Persistence Model

## Status

Proposed v0.1

## Purpose

This document defines how Atarix keeps state across a restart, a crash or a loss of power, and how that state is checked, recovered and removed.

It covers persistent objects, checksums, journals, snapshots, audit buffers and the cleanup of stored state. It does not define a filesystem, an on-disk layout or a storage device.

## Core Rule

```text
Persistence must be explicit and recoverable.
```

Nothing is kept by accident. Whatever is kept can be checked, recovered to a known state, and removed.

## Relationship To Other Specifications

This specification depends on:

- ATX-SPEC-003 Capability Model
- ATX-SPEC-004 Lifecycle Model
- ATX-SPEC-006 Object Model
- ATX-SPEC-009 Resource Model
- ATX-SPEC-010 Audit Model
- ATX-SPEC-011 Error Model
- ATX-SPEC-012 Versioning Model
- ATX-SPEC-013 Policy Model

This specification informs:

- ATX-SPEC-008 Directory Service Model
- ATX-SPEC-014 Bootstrap Security Model
- ATX-SPEC-015 POSIX Compatibility Model
- ATX-SPEC-016 Supervisor Management Fabric
- ATX-SPEC-018 Recovery and Reconciliation Model
- ATX-SPEC-020 Hash Table and Lookup Acceleration Model
- ATX-SPEC-021 Memory and Data Movement Model

## Principles

```text
Persistence is not ownership.
Stored state is evidence, not authority.
A valid checksum is not proof of origin.
A write is not durable until the store says so.
Unknown stored state must be explicit.
```

## Kinds Of State

| Kind | Survives | Examples |
|---|---|---|
| Volatile | Nothing | Caches, mailbox queues, CPU registers |
| Retained | A restart, but not a loss of power | A fault log in supervisor RAM, a RAM-backed audit journal |
| Persistent | A loss of power | Stored objects, the persistent audit journal, identity EEPROM contents |

A specification that stores something says which kind it is. Volatile is the default. Retained state is checked in the same way as persistent state, because RAM contents after a restart are uncertain.

## Persistent Objects

An object becomes persistent only by an explicit request that policy approves. ATX-SPEC-004 requires an owner, a reason, a scope, a recovery behavior, a removal path, audit visibility and a schema version. Each stored object therefore has a header with:

| Field | Use |
|---|---|
| Magic and format version | ATX-SPEC-012 |
| Object identity, u64 | Never reused, as ATX-SPEC-006 requires |
| Object type and schema version | How to read the content |
| Generation, u64 | Goes up with each committed change |
| Owner identity | Who is accountable. It is not a grant |
| Lifecycle state | A state from ATX-SPEC-004, and whether the object is a tombstone |
| Length of the content, u64 | Checked before use |
| Checksum of the content, and of the header | See below |
| Created and changed times | Wall-clock time as in the [data model](../specifications/data-model-and-endianness-v1.md). Zero if unknown |

This is a list of what the header must hold. The byte layout belongs to a later format specification.

Rules:

1. Stored data holds no addresses. It refers to other objects by identity and generation.
2. Names are not stored in the object as identity. They are directory bindings.
3. Generation, not time, decides which of two copies is newer. The clock may be wrong or unknown.
4. A reader treats every stored length, count and offset as untrusted input.

### Capabilities and stored state

A live capability is not stored as something that works when it is read back. What may be stored is a record that a grant existed, for audit or for a new decision. After a restart, the issuer decides again, under current policy and revocation state. This follows ATX-SPEC-018: recovery restores trust, not authority.

## Checksums

1. Every stored object, journal record and snapshot has a checksum. It is verified on every read from the medium, before the content is used.
2. A checksum covers the version, the identity, the generation and the length as well as the content. A correct block in the wrong place is then detected.
3. Where one object refers to another, the reference should hold the target's checksum or generation. An old copy that is valid in itself is then detected.
4. A mismatch is a storage error. The data is not used, not repaired by guessing, and not overwritten until the evidence is recorded.
5. A CRC finds accidental damage only. Data that must be proof against a deliberate change needs a signature or a keyed digest, with an established algorithm. ATX-SPEC-014 covers that for boot images.

The format specification for each object chooses the algorithm. Existing formats use CRC-32 and CRC-32C.

A background scrub reads stored objects and verifies them, so that damage is found while another copy may still be good. It has a limit on the bandwidth it uses, and its results are audited.

## Commit

A change to persistent state is atomic. After a crash, a reader finds the old state or the new state, never a mixture.

The order is:

```text
1. Write the new data to free space
2. Make it durable
3. Write the commit record, which has its own checksum
4. Make it durable
5. Report success
6. Release the old space, when nothing refers to it
```

- Data in use is not overwritten in place. The one exception is a format with two copies that are written one after the other.
- Success is reported only after step 4. A caller that accepts less, such as a buffered write, asks for it and is told which it got.
- If a device cannot say when data is durable, the store reports that durability is not guaranteed. It does not assume it.
- A commit whose outcome is unknown is reported as unknown. It is not reported as failed, because the caller might then repeat it.

## Journals

A journal is an ordered list of records, written before the change that they describe takes effect elsewhere.

Each record has:

```text
Journal identity
Sequence number
Format version
Record type
Target identity and generation
Length
Checksum
```

Replay follows these rules:

1. It starts at the last checkpoint and goes in order of sequence number.
2. It stops at the first record that is missing, damaged or incomplete. It does not skip that record to reach later ones.
3. A damaged record at the very end is normal after a crash. It is discarded and noted. A damaged record with valid records after it is corruption, and the journal is quarantined.
4. It applies a record only if the target's generation is the one the record expects. Replaying twice therefore gives the same result as once.
5. It stops at a record whose version is unsupported or that is unknown and mandatory (ATX-SPEC-012).
6. It never recreates a capability, an owner or a policy decision. A record of a grant is passed to its issuer as information.
7. Its result is audited: the first and last sequence, the number applied, and why it stopped.

A journal has a fixed limit. Before it is full, the store writes a checkpoint and releases old records. If it cannot, it refuses new changes. It does not overwrite records that are still needed.

## Snapshots

A snapshot is a read-only object that keeps the state of a set of objects at one commit.

- It is consistent: it contains whole commits only.
- It has its own identity, owner, version, checksum, lifetime and space account.
- Making one needs authority over every object in it. Reading one needs a capability for the snapshot, and that gives no access to the live objects.
- It does not bring back a revoked capability or a deleted object by itself.
- A rollback is a new commit that takes its content from the snapshot. The generation goes up, not back. It needs its own authority, and it is audited.
- Audit records made after the snapshot are kept through a rollback.

A snapshot on the same device is not a backup.

## Audit Storage

ATX-SPEC-010 defines levels L0 to L5. This specification gives the storage rules for them.

| Level | Kind of state | Rule |
|---|---|---|
| L0 Supervisor audit buffer | Retained | Separate from the operational buffers. Each record has a sequence number and a checksum |
| L1 Operational ingress buffer | Volatile | Appending never waits for a disk |
| L2 RAM-backed journal | Retained if the card keeps power | Verified after a restart before it is imported |
| L3 Persistent journal | Persistent | Append only. The journal rules above apply |
| L4 Copy-on-write dataset | Persistent | The commit and snapshot rules above apply |
| L5 Archive or replica | Persistent, on another device | Verified when it arrives |

- A record moves up a level by copying. The lower copy is released only after the higher copy is durable and verified.
- Sequence numbers show a gap. When a buffer overflows, the loss is counted and recorded as an audit event of its own.
- If persistent storage is lost, audit generation goes on in the buffers and the state is reported as degraded.
- Space for audit is reserved. Other objects cannot use it.
- An audit record is removed only by a retention policy, and the removal is audited.

## Recovery

ATX-SPEC-018 defines recovery and reconciliation for the whole system. Storage does its part in this order:

| Step | Storage action | In ATX-SPEC-018 |
|---|---|---|
| 1 | Open the store read-only. Verify its header, version and last valid commit | Verify integrity |
| 2 | Import retained audit records | Audit continuity |
| 3 | Replay the journal by the rules above | Journal replay |
| 4 | Verify objects that the journal touched. Leave the rest to the scrub | Checksum verification |
| 5 | Quarantine what fails, and keep the evidence | Quarantine |
| 6 | Report one of the ATX-SPEC-018 outcomes, such as CONSISTENT, REPAIRED, QUARANTINED or UNKNOWN | Reconciliation outcomes |
| 7 | Allow writing, when policy accepts that outcome | Normal or degraded operation |

- Storage says whether the bytes are what was committed. It does not say whether they agree with the directory, the resource records or the capability state. Those comparisons are reconciliation, and they belong to ATX-SPEC-018.
- Until reconciliation is complete, recovered objects are in the lifecycle state RECOVERING. An operation that needs authority from uncertain state is refused.
- Repair uses another verified copy only. If there is none, the object stays quarantined.
- An interrupted recovery can be started again from step 1.
- The supervisor's recovery path does not depend on this store.

## Cleanup And Release

ATX-SPEC-004 requires a cleanup path for everything that exists. For stored state:

1. Removing an object first commits a tombstone, with its identity and last generation. New access is refused from then on.
2. Capabilities for the object are revoked, and its directory bindings are removed or marked stale.
3. The space is released when no snapshot, journal record or running transfer refers to it.
4. The tombstone stays as long as an old reference could still exist. The identity is never reused, even after the tombstone is gone.
5. The resource account is credited when the space is released, not when the object is removed (ATX-SPEC-009).
6. If a step fails, the object is quarantined and the failure is reported. Cleanup failure is a security event.

| Event | Effect on stored state |
|---|---|
| Lease expires | The object is removed as above. It does not become permanent |
| Owner disappears | Policy names a new responsible authority or removes the object. Until then it is not writable |
| Capability is revoked | Access ends. The object stays, because access and existence are separate |
| Service is uninstalled | Its objects are listed, then kept or removed by an explicit choice |
| Object is destroyed while a snapshot holds it | The live object goes. The content stays in the snapshot until that is removed |
| Quarantined object | Not removed automatically. It needs an authorized decision |

Releasing space does not erase it. When the content must not be recoverable, the request says so, and the store reports whether the medium can do it. Before space is given to another owner, it is cleared, or reads of it return zeros until it is written.

## Limits And Exhaustion

- Every persistent object is charged to a resource account.
- The store keeps enough free space to commit a removal, a tombstone and an audit record. A full store can therefore still be cleaned.
- A store that is full refuses new data with an explicit error. It does not drop older data to make room.

## Storage Service

Persistent storage is reached through a service (ATX-SPEC-019), by capability, as extents with handles and u64 lengths. A client does not see device addresses. DMA into a client's buffer follows ATX-SPEC-021 and the [DMA engine](../specifications/dma-engine-v1.md).

A store holds data as removable media does: its contents are untrusted until verified, even when the card that carries it is trusted.

## What Exists Today

There is no storage service, journal or snapshot in this repository. Two persistent formats are defined: the [identity EEPROM](../specifications/identity-eeprom-v1.md) and the [discovery image](../specifications/discovery-rom-format-v1.md). They predate this specification, and are small images written during provisioning. They have a magic value, a version, a length and a checksum. They do not have a generation, an owner or a commit rule, so they are exceptions to the header list above. An identity EEPROM update that loses power is found by its CRC, not recovered.

Copy-on-write storage with the properties of ZFS is a target from ATX-SPEC-010, not a dependency.

## Audit

These events are audited:

```text
Persistent state created or removed
Checksum mismatch
Journal replay, with its result
Snapshot created, removed or used for a rollback
Store opened degraded, or read-only
Object quarantined or released from quarantine
Cleanup failed
Audit records lost
```

## Required Tests

```text
Power loss at each commit step leaves the old or the new state
Checksum mismatch prevents use of the data
Correct block in the wrong place is detected
Replay run twice gives the same result
Damaged last record is discarded, and damage in the middle causes quarantine
Unsupported version stops replay
Recovery does not restore a revoked capability
Rollback raises the generation and keeps later audit records
Removed object cannot be reached by an old reference
Full store still accepts a removal
Audit overflow is counted and reported
```

## Required Future Work

- Define the stored object header, journal record and commit record as byte formats.
- Define the storage service interface and its message types.
- Define retention policy records in ATX-SPEC-013.
- Decide whether the identity EEPROM needs two copies for safe updates.
- Choose the first storage device for a prototype.

## Open Questions

Q-001: Which card holds the first persistent store?

Q-002: What is the longest time that audit records may stay in volatile memory?

Q-003: Is encryption at rest needed, and who holds the keys?

## Summary

Stored state is kept on purpose, checked before use, changed atomically, recovered to a commit that is known to be whole, and removed completely. It never carries authority across a restart.
