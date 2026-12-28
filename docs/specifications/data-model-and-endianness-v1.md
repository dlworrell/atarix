<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:a96a31ea-4df6-43d7-8a5b-edf8ff3f1eb2
-->

# Data Model and Endianness v1

## Purpose

This document defines the canonical ATARIX data model used by firmware, Discovery ROMs, Service Directory records, mailbox packets, DMA descriptors, Boot Information Blocks, Fabric CSRs, and future processor cards.

This document exists to prevent accidental coupling between the W65C816 CPU-local view of the machine and the wider Fabric Northbridge view of the system.

## Core Rules

```text
All ATARIX-defined binary structures are little-endian.

CPU Width != Fabric Width.
Address != Handle.
CPU-local SRAM is for execution.
CPU-local DMA memory is for exchange.
```

These rules apply unless a later specification explicitly states otherwise.

## Endianness

ATARIX structures are little-endian.

This includes:

- Discovery ROM records
- Identity EEPROM records
- capability records
- Service Directory records
- Boot Information Blocks
- mailbox headers
- mailbox payload descriptors
- DMA descriptors
- Fabric CSR fields
- kernel image headers
- monitor records
- provisioning records

The W65C816 is little-endian, and keeping the full architecture little-endian avoids unnecessary conversion in firmware and early bring-up code.

Future processor cards that use a different native byte order must adapt at the CPU-card boundary and present ATARIX-defined structures in little-endian form.

## CPU Width Is Not System Width

The W65C816 has 8-bit and 16-bit registers and a 24-bit address space. Atarix also has an FPGA fabric, mailbox protocols, DMA descriptors, supervisor logs, memory-service objects and, later, 32-bit and 64-bit processors. Those formats use 8-bit, 16-bit, 24-bit, 32-bit and 64-bit fields as each one needs.

## Integer Widths

```text
u8   Unsigned 8-bit integer
u16  Unsigned 16-bit integer
u24  Unsigned 24-bit integer
u32  Unsigned 32-bit integer
u64  Unsigned 64-bit integer
```

Avoid signed integers in hardware-facing protocols unless the format needs them.

## Address Classes

```text
W65C816 CPU-local address   u24
Future 32-bit CPU address   u32
Future 64-bit CPU address   u64
Fabric register offset      u32
Fabric address              u64
Resource, service and DMA handles   u64
Memory object identifier    u64
Memory object offset        u64
Persistent storage offset   u64
```

A u24 field is never a universal Atarix address.

## CPU-Local Address Model

The W65C816 CPU-local address model is 24-bit. A u24 address is stored least significant byte first.

Use type name:

```text
atarix_u24_cpu_addr
```

A CPU-local address refers only to memory visible in the local W65C816 CPU-card address space.

CPU-local addresses must not be used as Fabric addresses, service handles, DMA handles, or global resource identifiers.

## Fabric Address Model

Fabric addresses are 64-bit.

Use type name:

```text
atarix_u64_fabric_addr
```

A Fabric address refers to a fabric-visible memory or resource address, not a W65C816 CPU-local address.

The W65C816 does not directly expose or directly address the complete fabric address space.

## Resource Handles

Resource handles are 64-bit opaque identifiers.

Use type name:

```text
atarix_u64_resource_handle
```

A resource handle is not an address.

Handles may identify:

- services
- devices
- DMA buffers
- mailboxes
- capabilities
- boot resources
- provisioning records
- diagnostic streams

Software must not infer physical address layout from a handle value.

## Service Handles

Service handles are 64-bit opaque identifiers.

Use type name:

```text
atarix_u64_service_handle
```

The Service Directory maps discovered services to service handles. Operating systems and firmware components should bind to service handles rather than physical slots or fixed addresses.

## DMA Handles

DMA handles are 64-bit opaque identifiers.

Use type name:

```text
atarix_u64_dma_handle
```

A DMA handle represents an authorized DMA buffer, window, or transaction context.

DMA handles should be capability-checked and should not be interpreted as raw addresses.

## CPU-Local DMA Boundary

CPU-local DMA memory is the translation boundary between the W65C816 CPU-local world and the Fabric Northbridge world.

```text
W65C816 CPU-local address
    -> CPU-local DMA buffer
    -> CPU-card DMA shim
    -> Fabric address / service handle / DMA handle
```

The Fabric Northbridge should not DMA directly into arbitrary CPU-local SRAM.

## Alignment

Fabric-visible structures should be naturally aligned for 64-bit transport unless a compact ROM format explicitly requires otherwise.

Recommended defaults:

```text
16-bit fields  aligned to 2 bytes
32-bit fields  aligned to 4 bytes
64-bit fields  aligned to 8 bytes
records        aligned to 8 bytes where practical
```

Discovery ROM and Identity EEPROM formats may use compact layouts, but must define alignment explicitly.

W65C816 firmware must not assume that a structure from outside is aligned unless its specification guarantees it.

## Length Fields

Choose the width of a length field by the size the resource can reach:

| Width | Use |
|---|---|
| u16 | Small local records: TLV records, short names, compact firmware tables |
| u32 | Transfers and images: DMA transfer length, boot image length, extended mailbox payload length, fabric buffer size |
| u64 | Persistent or large resources: memory-service object size, storage extent, large accelerator buffer, large byte offset |

A format that starts with a u32 length and may need more later reserves one value:

```text
u32 length != $FFFFFFFF
    the length is this value

u32 length == $FFFFFFFF
    the length follows as u64
```

A format that is expected to describe large resources from the start uses u64 directly, without this form.

## Timestamps

A timestamp is u64. No format uses a 32-bit time.

| Kind | Meaning | Use |
|---|---|---|
| Wall-clock time | Microseconds since the Unix epoch, 1970-01-01 00:00:00 UTC. Zero means the time is not known | Identity and provisioning records, maintenance and audit records |
| Monotonic time | Microseconds on the fabric monotonic timer. It is comparable only within one power cycle | Deadlines, watchdogs, measurements, traces and fault logs |

Each specification says which kind each of its fields holds. A format that needs another tick rate says so. [Timing and Observability](../architecture/timing-observability-v1.md) defines the clocks and rules out wall-clock time for scheduling.

## Reserved Fields

A writer sets reserved fields to zero. A reader ignores them, unless a later specification defines them or the format's own specification says to reject a nonzero value.

## Versioning

A binary format includes a version field, or its parent structure defines the version.

- A major version change may break compatibility.
- A minor version change is backward compatible.
- A reader ignores unknown optional fields.
- A reader fails on unknown mandatory fields.

## Registers Wider Than the CPU Access

A fabric register may hold an 8-bit, 16-bit, 32-bit or 64-bit value. When it is wider than one CPU access, its register block defines:

- the access order
- whether a read latches a snapshot
- whether a write takes effect on the final byte
- whether a partial write is legal

This matters most for 64-bit counters, timestamps, large address registers and capability identifiers.

## Memory-Service Objects

An object has a u64 identifier and a u64 size. The W65C816 maps part of it through a 16 KiB, 32 KiB or 64 KiB window. A later CPU card may map more of the same object without a change to the object model.

```text
Memory object ID   u64
Object size        u64
Window offset      u64
Window length      u16 or u32, depending on the aperture
```

## Integer Type Names

Preferred architectural type names:

```text
atarix_u8
atarix_u16
atarix_u24_cpu_addr
atarix_u32
atarix_u64
atarix_u64_fabric_addr
atarix_u64_resource_handle
atarix_u64_service_handle
atarix_u64_dma_handle
```

These names should be reflected in future C headers under `include/atarix/`.

## Binary Format Policy

New binary specifications should explicitly state:

- endianness
- field width
- alignment
- record version
- checksum or integrity mechanism
- whether a value is an address or a handle
- whether an address is CPU-local or fabric-visible

No binary format should use an unqualified word such as `address` when `cpu_local_address`, `fabric_address`, or `handle` is meant.

## Future Processor Cards

ATARIX must support future 32-bit and 64-bit processor cards without changing resource interfaces.

Therefore:

- service handles remain 64-bit
- DMA handles remain 64-bit
- fabric addresses remain 64-bit
- binary structures remain little-endian
- CPU-specific address sizes remain local to each CPU card

## Design Consequence

The W65C816 is a first-class ATARIX CPU node, but it does not define the width of the whole machine.

The Fabric Northbridge defines the system-level transport and resource model.

## History

This document includes the width, length, timestamp, reserved-field, version and register rules of the earlier [Data Model and Endianness](data-model-and-endianness.md), which it supersedes. The earlier document preferred seconds for wall-clock time. This one uses microseconds, as [Identity EEPROM v1](identity-eeprom-v1.md) and `include/atarix/identity_eeprom.h` do.
