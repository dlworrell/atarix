<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:365f3bc9-7a8d-4edc-add1-82db51d7a9fd
-->

# ATARIX Security Architecture

## Status

Adopted security architecture specification.

This document defines the ATARIX security model, including privilege rings, capability-mediated access, DMA controls, device trust boundaries, accelerator isolation, supervisor recovery, and future multiprocessor considerations.

## Principle

Devices are not trusted by default.

Security is designed into the architecture rather than added later.

ATARIX uses two complementary concepts:

```text
Privilege Rings
    define execution authority.

Capabilities
    define resource authority.
```

A privilege ring answers:

```text
What kind of code is this?
```

A capability answers:

```text
What specific resource may this code or device access?
```

Both are required for a complete security model.

## Privilege Ring Model

ATARIX defines its rings in the [ring security decision](../adr/ADR-0024-ring-security-model.md), and `include/atarix/rings.h` gives their values. Software runs in Ring 0 to Ring 3, described below. Ring -2 (supervisor) and Ring -1 (fabric and platform firmware) sit above the kernel, and Ring 4 is quarantine, which has no authority.

These rings are inspired by conventional Ring 0 through Ring 3 operating-system models, but they must be adapted to the W65C816 and FPGA-fabric environment.

The W65C816 does not provide native x86-style hardware rings. Therefore, rings are initially a software and fabric-enforced design discipline, with increasing hardware assistance added over time.

## Ring 0 - Kernel and Core Authority

Ring 0 is the most privileged normal execution ring.

Responsibilities:

- Kernel execution.
- Memory-management policy.
- Capability broker.
- Device-driver authority assignment.
- Interrupt-core management.
- DMA grant creation.
- Fabric configuration policy.

Ring 0 may request privileged fabric operations, but it should still use explicit capability records rather than relying on implicit trust.

Ring 0 does not replace the supervisor management plane.

## Ring 1 - Drivers and Privileged Runtime Services

Ring 1 contains the code that operates hardware on behalf of the kernel.

Examples:

- Device drivers, including block-device drivers.
- Kernel-adjacent services, such as the memory-service manager.
- Hardware-facing software services.
- Accelerator runtime services that operate the device.

Ring 1 components receive narrow capabilities tied to specific devices, buffers, mailboxes, and interrupts. They do not receive unrestricted access by default.

A Ring 1 driver should be restartable where practical, and its failure should not normally crash the whole machine.

## Ring 2 - User-Space Services

Ring 2 contains trusted but separable services that reach hardware only through Ring 1 or the fabric.

Examples:

- Filesystem service.
- Network service.
- Storage service.
- Console service.
- Protocol workers.
- Debug agents.
- User-session support services.

Ring 2 components operate with explicit service capabilities. Ring 2 services should be restartable where practical.

## Ring 3 - User Programs and Untrusted Code

Ring 3 contains ordinary user programs and experimental code.

Ring 3 code should not directly access:

- Raw device registers.
- DMA engines.
- Fabric configuration registers.
- Supervisor controls.
- Privileged interrupt routing.
- Unmediated memory windows.

Ring 3 code must request services through system calls, mailboxes, or mediated service APIs.

## Supervisor Plane - Ring -2

The supervisor controller is outside the Ring 0 through Ring 3 execution model. The ring model gives it Ring -2, above the fabric and the kernel.

The supervisor is a management and recovery authority, not an application execution ring.

Responsibilities:

- RTC.
- Watchdogs.
- Reset control.
- Fault logging.
- Power-good monitoring.
- Slot quarantine.
- Recovery-mode entry.
- Golden ROM or golden bitstream selection.

The supervisor should not silently perform normal data-plane work.

The supervisor may reset or quarantine Ring 0 failures, fabric failures, CPU-card failures, or device failures.

See:

```text
docs/hardware/supervisor-card-v1.md
docs/architecture/management-anomaly-detection-v1.md
```

## Capability Model

Capabilities define specific resource authority.

Capabilities describe:

- Resource ownership.
- Allowed operations.
- Address windows.
- DMA permissions.
- Mailbox permissions.
- Device permissions.
- Revocation policy.

Capabilities prevent the ring model from becoming too coarse.

For example, two Ring 2 services may both be trusted services, but only the storage service should receive access to the storage resource.

See:

```text
docs/architecture/ATX-SPEC-003-Capability-Model.md
```

## Ring and Capability Interaction

Access decisions should consider both ring and capability.

Example policy:

```text
Ring 0 + valid fabric capability
    -> may configure fabric service

Ring 1 + valid device capability
    -> may operate assigned device

Ring 2 + valid mailbox capability
    -> may submit commands to assigned service

Ring 3 + no capability
    -> denied
```

Being in a privileged ring is not enough to access every resource.

Having a capability is not enough if the caller is executing in a ring that is not allowed to exercise that kind of capability.

## DMA Security

DMA access must be mediated.

DMA requests require:

1. Valid DMA capability.
2. Valid memory capability.
3. Valid ownership chain.
4. Ring policy allowing the request.

Future FPGA fabric components may participate in:

- DMA authorization.
- DMA isolation.
- DMA revocation.
- Fault reporting.
- Timeout enforcement.

No device should receive unrestricted DMA access to system memory.

See:

```text
docs/specifications/dma-engine-v1.md
```

## Device Trust Model

Devices receive explicit access grants.

No device should automatically gain unrestricted memory visibility or register access simply because it is physically installed.

Device discovery should describe:

- Device identity.
- Required capabilities.
- DMA needs.
- Mailbox endpoints.
- Interrupt sources.
- Driver binding requirements.

See:

```text
docs/specifications/discovery-rom-format-v1.md
```

## Fabric Security

The FPGA fabric is an enforcement assistant.

The fabric may implement:

- Register access filtering.
- DMA bounds checking.
- Interrupt routing control.
- Mailbox endpoint control.
- Discovery visibility.
- Fault counters.
- Capability lookup acceleration.

The fabric should not become an undocumented black box.

Security-relevant fabric behavior must be described by stable register, mailbox, and discovery specifications.

## Multiprocessor Security

Future CPU modules should communicate through mediated interfaces.

Examples:

- Mailboxes.
- Shared queues.
- Controlled memory windows.
- Capability-backed DMA buffers.

Each CPU card should retain local bank-zero isolation.

A future secondary CPU should not automatically obtain Ring 0 authority merely because it is physically installed.

CPU-card identity, boot state, and assigned authority should be explicit.

## Accelerator Security

Accelerators are treated as powerful but untrusted participants.

They receive explicit capabilities and controlled access to resources.

Accelerator jobs should follow this pattern:

```text
1. Discover accelerator.
2. Allocate buffers.
3. Grant narrow memory capability.
4. Grant accelerator execution capability.
5. Submit job through mailbox or command queue.
6. Validate completion.
7. Revoke temporary capabilities.
```

Accelerators should never receive unrestricted access to CPU-local memory or kernel memory.

## Recovery and Fault Isolation

Security failures should degrade safely.

Possible recovery actions:

- Revoke capability.
- Disable DMA channel.
- Reset service.
- Reset slot.
- Quarantine card.
- Enter recovery mode.
- Preserve fault log for diagnosis.

The supervisor controller should assist recovery and fault isolation.

## Rev A Enforcement Strategy

Rev A does not need to implement full hardware isolation.

Rev A should establish the policy structure and make violations visible.

Recommended Rev A behavior:

- Define Rings 0-3 in software architecture.
- Keep the supervisor in Ring -2, outside the rings that software runs in.
- Require capabilities in firmware interfaces where practical.
- Prevent unrestricted DMA.
- Log denied or invalid accesses.
- Keep dangerous features disabled by default.
- Provide recovery mode.

## Future Enforcement Strategy

Later revisions may add:

- FPGA access-control tables.
- Hardware-assisted DMA bounds checking.
- MMU or window-mapping experiments.
- Per-ring memory windows.
- Capability-tagged mailbox endpoints.
- ABORT-based protection faults.
- Slot quarantine.

## Design Principle

ATARIX should not rely on a single security mechanism.

Use rings for broad execution privilege.

Use capabilities for precise resource authority.

Use the supervisor for recovery and accountability.

Use the FPGA fabric for mediation and enforcement assistance.

## Open Questions

- How Ring 0 through Ring 3 transitions are represented in the OS.
- Whether Ring 3 is enforced by software convention, memory windows, or future MMU logic.
- Whether ABORT should signal protection violations.
- How capabilities are stored and revoked.
- Whether capability tables live in system RAM, supervisor memory, or fabric memory.
- How secondary CPU cards acquire initial authority.
- Whether signed boot images are required before multi-user operation.
