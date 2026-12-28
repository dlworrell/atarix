<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:a984a07d-2ac6-4235-ac45-f2ca7378729c
-->

# 65C816 Constraints on the Kernel

Status: Active

## Purpose

This is the entry point for what the W65C816S imposes on the Atarix kernel, its toolchain, its memory layout and its interrupt handling. It adds no registers, addresses or calling conventions. Those belong to the specifications it links to.

Each statement is one of:

- **Fact:** a property of the processor, from the [WDC W65C816S datasheet](https://www.westerndesigncenter.com/wdc/documentation/w65c816s.pdf) (March 13, 2024). The section or table is given.
- **Choice:** something Atarix has decided or proposed, with the document that says so.
- **Open:** a question that needs a decision or a measurement.

## Summary

| Constraint | Affects |
|---|---|
| Stack, direct page and vectors are all in bank 0 | Linker layout, memory management, number of threads |
| Code cannot run across a 64 KiB bank boundary | Linker layout, module format |
| Interrupt entry saves only PBR, PC and P | Interrupt ABI |
| Register widths are processor state, not part of the instruction | Every ABI boundary, assembler and compiler |
| No privilege levels and no memory protection | Security model, fabric |
| An 8-bit bus moves a 16-bit value in two cycles | Device registers, shared memory, performance |

## Bus and data width

- **Fact:** the external data bus is 8 bits. Two memory cycles are required to transfer a 16-bit value (2.16).
- **Fact:** the accumulator is 16 bits wide when M=0, and the index registers when X=0. In emulation mode both flags are always 1 (2.4, 2.7, 2.8).
- **Fact:** an interrupt is taken after the current instruction completes (2.18, 2.21). So one 16-bit load or store cannot be split by an interrupt on the same CPU.
- **Fact:** the memory lock signal MLB marks the read-modify-write cycles of ASL, DEC, INC, LSR, ROL, ROR, TRB and TSB (2.19). It is not asserted for an ordinary 16-bit load or store, so another bus master or a device can change the value between the two bytes.
- **Choice:** a device value that spans registers is latched when its low byte is read ([ATX-SPEC-022](../ATX-SPEC-022-CPU-Card-Platform-Contract.md#conventions)).

The kernel therefore needs a latch, a lock or a sequence number for every shared value wider than 8 bits that something other than its own CPU writes.

## Banks and addresses

- **Fact:** the address space is 24 bits: 16 MiB, in 256 banks of 64 KiB (section 3).
- **Fact:** the program counter wraps within its bank. Only RTI, RTL, JML, JSL and JMP absolute long change the program bank, and a code segment may not span a bank boundary (3.4).
- **Fact:** data may span banks. Absolute indexed addressing carries into the next bank (3.5, 7.3).
- **Fact:** absolute addressing takes its bank from the data bank register DBR (3.5.1). MVN and MVP leave DBR set to their destination bank (7.18).

| Operation | Cycles | Source |
|---|---|---|
| JSR absolute, then RTS | 6 + 6 | Table 5-7 |
| JSL, then RTL | 8 + 6 | Table 5-7 |
| Load, absolute, 8-bit or 16-bit | 4 or 5 | Table 5-7 |
| Load, absolute long, 8-bit or 16-bit | 5 or 6 | Table 5-7 |
| MVN or MVP, for each byte | 7 | Table 5-7 |

A call to another bank costs 2 more cycles than a near call, and 1 more byte for both the instruction and the return address. The larger cost is that a near routine and a far routine end differently (RTS or RTL), so the choice is part of each routine's interface.

- **Open:** which kernel entry points are far, and whether every routine that crosses a module is far by rule.

## Bank 0

- **Fact:** all stack operations use bank 0. In native mode the stack pointer is 16 bits (2.11, 7.1).
- **Fact:** direct addressing always uses bank 0, at an offset given by the 16-bit register D (2.6). It costs 1 more cycle when the low byte of D is not zero (Table 5-7, note 2).
- **Fact:** the vectors are always fetched from bank 0, at `$00FFE0-$00FFFF` (3.1, 3.5.22).
- **Choice:** in the Rev A emulation profile, bank 0 has RAM at `$000000-$00BFFF`, I/O at `$00C000-$00DFFF` and ROM above that ([address map](../ATX-SPEC-022-CPU-Card-Platform-Contract.md#address-map)).
- **Choice:** each CPU card has its own bank 0 ([CPU card architecture](../../hardware/cpu-card-architecture-v1.md)).

So every kernel stack, every thread stack and every direct page on a card share 48 KiB, together with any code or data that must be there. For example, 32 threads with a 1 KiB stack and a 256-byte direct page each would take 40 KiB. This limit, not the 15 MiB of RAM, decides how many threads can have their stacks in place at once.

- **Open:** the size of a thread's stack and direct page, and whether idle stacks are copied out of bank 0. A copy with MVN costs 7 cycles a byte, so it needs a measurement.

## Processor state

- **Fact:** reset starts the processor in emulation mode with D, DBR and PBR zero. The low byte of the stack pointer is not initialized (2.25).
- **Fact:** switching to emulation mode sets M and X, forces the high byte of the stack pointer to `$01` and clears the high bytes of X and Y (7.10).
- **Fact:** setting X to 1 in native mode also clears the high bytes of X and Y (2.7).
- **Fact:** the length of an immediate operand depends on M and X (Table 5-7, note 1). An assembler or disassembler that has the wrong width reads the following bytes as different instructions.
- **Choice:** the kernel runs in native mode. The monitor hands over with E=0, M=0 and X=0 ([kernel entry state](../ATX-SPEC-022-CPU-Card-Platform-Contract.md#kernel-entry-state)). The [ABI draft](../../specifications/abi-v1.md) uses the same widths and requires code to restore them at an ABI boundary.

## Interrupts and software traps

| Event | Native vector | Emulation vector |
|---|---|---|
| COP | `$00FFE4` | `$00FFF4` |
| BRK | `$00FFE6` | `$00FFFE`, shared with IRQ |
| ABORT | `$00FFE8` | `$00FFF8` |
| NMI | `$00FFEA` | `$00FFFA` |
| RESET | None: reset always enters emulation mode | `$00FFFC` |
| IRQ | `$00FFEE` | `$00FFFE` |

- **Fact:** in native mode, entry pushes 4 bytes: PBR, the two bytes of PC, and P. It then clears PBR (2.18, 2.21, 7.11). In emulation mode PBR is cleared but not saved.
- **Fact:** nothing else is saved. The handler starts with the interrupted code's A, X, Y, D, DBR and register widths. It must set the widths before it saves a register, and set D and DBR before it uses direct or absolute addressing.
- **Fact:** entry clears the decimal flag (7.12).
- **Fact:** native entry takes 8 cycles and RTI takes 7, before a handler saves anything (Table 5-7).
- **Fact:** an RTI must run in the mode that took the interrupt (7.11.3).
- **Fact:** IRQ is level sensitive, so it repeats until the source is cleared. NMI is edge sensitive, so it can arrive inside another handler (2.18, 2.21).
- **Fact:** ABORT stops the current instruction from changing any register, and returns to that same instruction (2.13). The instruction set has the means for a fault that is repaired and retried. Section 7.4 lists cases where a late ABORT changes state anyway.
- **Fact:** COP carries a signature byte. `$00-$7F` are for users, and `$80-$FF` are reserved by WDC (7.15).
- **Choice:** NMI belongs to the supervisor, and ABORT is not driven in the Rev A emulation profile ([interrupt architecture](../../specifications/interrupt-architecture-v1.md), ATX-SPEC-022).
- **Open:** the vectors are in ROM in that profile, and no document says how a kernel installs its own handlers. [Issue 200](https://github.com/dlworrell/atarix/issues/200) covers that, the saved frame and the system call convention.

## Protection

- **Fact:** the processor has no user and supervisor modes and no memory management unit. Any code can change the interrupt flag, the stack pointer or any address it can reach.
- **Choice:** rings are a software and fabric discipline, not a processor feature ([Security Architecture](../security.md)).

A ring check in the kernel stops well-behaved code only. Enforcement against hostile code has to sit outside the processor, in the bridge or the fabric. Until it does, code in one CPU card's address space is one protection domain.

## Data in memory and data on the wire

- **Choice:** formats that leave the CPU follow the [data model](../../specifications/data-model-and-endianness-v1.md): little-endian, u64 handles, no pointers. They are checked before use.
- **Fact:** a u64 field takes four 16-bit operations to load, compare or copy, and each one takes two data cycles.

The kernel should keep the fields it uses often in a small local form, such as a 16-bit table index, and convert at the boundary. A handle taken from a message is looked up once and is not used as an index before the check.

- **Open:** which tables sit in bank 0 for the shorter direct-page access, and what that saves. This needs a cycle count on the simulated machine.

## Toolchain

- **Choice:** the ROM monitor is assembled with ca65 and linked with ld65. The [toolchain strategy](../../engineering/toolchain-and-build-strategy-v1.md) describes the other tools.
- **Open:** which C compiler, if any, is used for the kernel. This note makes no claim that a mainstream compiler, linker or post-link optimizer supports this target. A candidate has to show the points below on a small test before it is chosen.

A usable toolchain must:

- keep each code segment inside one bank, and report one that does not fit
- place stacks, direct pages and vectors in bank 0, and report an overflow
- track M and X across branches and calls
- distinguish near and far calls and pointers
- know the DBR value that each routine assumes

## DRAC030 as a source of ideas

The [65C816 XL/XE OS](https://drac030.krap.pl/en-specyfikacja.php) by DRAC030 is a working system for this processor on Atari computers. It is a lineage and a research input, not a specification for Atarix. It shows:

- **A COP system call.** A 16-bit JSR cannot reach ROM from another bank, and a jump table in ROM cannot be patched. The OS therefore uses COP: `#$00` calls the old OS, and `#$01` calls the memory manager with arguments on the stack.
- **RAM vectors.** The ROM handlers jump through 24-bit vectors in RAM, so software can replace them. This is one answer to issue 200.
- **The cost of saving everything.** Its author gives 63 cycles from an IRQ to the source check in native mode, against 12 in emulation mode, and 30 to return.
- **A width trap.** Its display-list interrupt starts with the X and Y widths unknown, and its manual shows how a handler that saves them in the wrong width corrupts the stack.
- **A page allocator.** It allocates 256-byte pages by a 16-bit page number, which keeps a 24-bit address out of the interface. It has flags to align a block to 64 KiB and to keep code inside one bank.
- **SYSDEF.** A small versioned record says which features exist, so programs do not test the ROM version. [Fabric Overview](../fabric/fabric-overview.md#discovery-and-capability-reporting) compares it with Atarix discovery.

## What each design must respect

| Design | Constraints | Follow-up |
|---|---|---|
| Linker layout | Bank-sized code segments, the 48 KiB of bank 0, near and far calls | A linker configuration, with the first kernel stub |
| System call ABI | Register widths, COP signatures, arguments outside the caller's DBR | [Issue 200](https://github.com/dlworrell/atarix/issues/200) |
| Interrupt ABI | What entry saves, unknown widths, vectors in ROM, level-triggered IRQ | [Issue 200](https://github.com/dlworrell/atarix/issues/200) |
| Memory management | Stacks and direct pages in bank 0, no MMU, 64 KiB banks for code | A kernel memory specification, when kernel work starts. [ATX-SPEC-021](../ATX-SPEC-021-Memory-and-Data-Movement-Model.md) gives the model |
| Fabric | Stalls through RDY, multi-byte registers, no protection in the CPU | [Fabric Overview](../fabric/fabric-overview.md) and its follow-up issues |
| Kernel hand-off | Native mode, valid stack and D, checked Boot Information Block | [ABI v1](../../specifications/abi-v1.md) and ATX-SPEC-022, which still differ on register use |

## What needs a measurement

None of these has been measured. The simulated machine of [ADR-0018](../../adr/ADR-0018-retire-mame-and-qemu-for-rtl-simulation.md) is where they can be.

- Cycles from IRQ to the first useful handler instruction, with a full save.
- Cycles for a system call and its return, by COP and by JSL.
- Cycles to switch threads, with stacks in place and with stacks copied.
- The number of CPU cycles lost to a fabric access.
