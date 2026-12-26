<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:35d69150-7a82-491c-8d9d-ed5469189147
-->

# ADR-0019: Lookup Accelerator Interface Contract

Status: Proposed
Date: 2026-12-26
Owner: ATARIX
Implements: Catylist ADR-0000 (ring 0); [ADR-0009](ADR-0009-observability-first.md) observability first; [ADR-0014](ADR-0014-testing-and-verification-strategy.md) testing and verification strategy
Specification: [ATX-SPEC-020](../architecture/ATX-SPEC-020-Hash-Table-and-Lookup-Acceleration-Model.md)
Provenance: drafted by Claude (Anthropic) at the owner's request, 2026-12-26. Acceptance is the owner's decision.

## Context

ATX-SPEC-020 requires that no probe runs before authorization, that the audit entry is committed before the response, that probing is bounded, and that lookups are generation-aware. It did not say when the accelerator samples its inputs, what a probe limit counts, or what an expected generation of zero means. The RTL filled those gaps in ways that broke the requirements:

- With `audit_ready` held high, which is how the system wrapper connects it, no audit entry was ever written.
- `ring_ok`, `capability_ok` and `policy_ok` were read after the request was accepted, so a value that changed in the meantime could authorize a denied request.
- A second request held on the bus was accepted without `req_ready`.
- `req_expected_generation` was printed and never compared ([Architecture Review 004, Finding 006](../reviews/Architecture-Review-004.md#finding-006-atx-spec-020-accelerator-ignores-the-expected-generation)).
- A probe limit of N compared N + 1 groups.

## Decision

1. **A request is what was on the bus when it was accepted.** Acceptance is the clock edge where `req_valid` and `req_ready` are both high. Every `req_*` field, the four authorization results and `table_base_resolved_id` are sampled on that edge only. Nothing that changes later affects the request.
2. **Table inputs are sampled when `probe_valid` is high.** `table_lookup_valid` low on that edge is a table timeout (status 14).
3. **`probe_limit` is the greatest number of 16-lane groups compared.** Reaching it without a match ends in a sequence error (status 5). Zero compares nothing and also ends in a sequence error, because a query without a probe budget is malformed.
4. **`expected_generation` pins the table generation, and zero means any.** A nonzero value that differs from the table's generation ends in the new status 15, `GENERATION_MISMATCH`, before any match is considered. The check repeats for each group fetched, so a table replaced part-way through a pinned query is refused. A table must therefore never publish generation zero.
5. **The audit entry transfers before the response is offered.** `audit_*` and `resp_*` each transfer on valid and ready, and hold still until then. Every accepted request, including a refused one, produces exactly one audit entry and one response.
6. **Reset abandons the request in progress.** It produces no response, and the accelerator is ready for a new request afterwards.

## Evidence

- `rtl/atarix/atx_spec_020_contract_tb.v` checks each rule through the system wrapper. On the earlier RTL, 18 of its 26 checks fail; all pass now.
- `scripts/rtl/run_atx_spec_020_formal.sh` proves rules 1 and 3 to 5 for every input sequence and any probe order, and bounds how long a request can take. Nine faults put back into the RTL one at a time, including late authorization, acceptance without `req_ready`, an unchecked generation and one extra group, all make the proof fail.
- `rtl/atarix/atx_spec_020_random_tb.v` compares 1,536 seeded cases with a reference model, with backpressure and resets, and the run fails unless every required coverage bin is hit.

These are simulation and proof results. Nothing here has run on hardware.

## Alternatives Considered

- **Report a generation mismatch as a sequence error.** Rejected: a caller could not tell a stale pin, which it should refresh, from an exhausted probe budget.
- **Treat zero as an ordinary generation.** Rejected: a caller with no pin would have no way to say so, and the existing payload has no spare flag for it.
- **Treat a probe limit of zero as "use the default".** Rejected: ATX-SPEC-020 makes the limit mandatory, and a silent default hides a malformed request.
- **Require the requester to hold authorization inputs stable.** Rejected: it makes the accelerator's safety depend on every caller behaving.

## Consequences

- `include/atarix/mailbox.h` gains status 15. Existing status values do not change.
- A caller that sent a nonzero `expected_generation` without meaning to pin it is now refused.
- A miss compares one group fewer than before for the same limit.
- Latency is unchanged in kind: one group costs three cycles, and a one-group hit takes seven cycles from acceptance to response with no backpressure.

## Open Points

These are outside this decision and remain with ATX-SPEC-020:

- A match on the 7-bit fingerprint identifies a candidate. Confirming the full key against the authoritative table is not implemented, so a returned identifier must not be used as a confirmed result.
- The audit window stores one byte per request, not the full record that the [integration notes](../architecture/ATX-SPEC-020-Hardware-Mailbox-Integration-Notes.md) call for.

## Future Revisions

Revisit this ADR if the accelerator accepts more than one request at a time, if the table gains a wait state longer than one cycle, or if the mailbox payload version changes.

## Status History

| Date | Status | Decision |
| --- | --- | --- |
| 2026-12-26 | Proposed | Drafted with the RTL that implements it. Awaiting owner review. |
