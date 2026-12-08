<!--
SPDX-FileCopyrightText: Donovan Worrell
SPDX-License-Identifier: Apache-2.0
Catalyst-File-ID: urn:uuid:7e9a4193-95ea-4f01-a02b-1aec2a52c54c
-->

# Architecture Decision Records

ADR documents capture significant architectural decisions.

## Required Sections

- Title
- Status
- Date
- Context
- Decision
- Evidence
- Alternatives Considered
- Consequences
- Future Revisions

## Engineering Rule

Major architectural decisions should be supported by evidence whenever practical.

Measure first. Decide second. Document always.

## Numbering

ADR-0000 is reserved for the Catylist Code of Conduct (ring 0): [ADR-0000](ADR-0000-catylist-code-of-conduct.md).

### The ADR-0000 conformance check

ADR-0000 is the standard local text from Catylist ADR-0000. It is not amended here: only its `Code version` line changes, after a Catylist amendment. This note therefore says where its consequence "Conformance with the Code is a required check on this repository" stands.

- **What the check is.** Catylist ADR-0000 §4 makes Code conformance a required status check in every governed repository's ruleset. AEMS implements it as the reusable `catylist-code-conformance` workflow: deterministic checks, such as ADR-0000 being present and pinned, the `ADR:` line and commit signatures, plus the AEMS AI enforcer prompt. It is trialled on `ruleset-sandbox` before it can block (Catylist ADR-0000, follow-up work item 1).
- **Where it stands here.** That workflow has not been published yet. It is not in this repository's workflows or among its required status checks, so nothing on this repository runs it. The pull request template's `ADR:` line supports review but is not a check.
- **Until it is required.** Code Laws 1, 2 and 6 are upheld on this repository by review only, as the Consequences of Catylist ADR-0000 state. Adding the check to this repository's ruleset is the per-repository change that follow-up item 1 describes. It needs the owner, because rulesets are repository settings.

ADR-0001
ADR-0002
ADR-0003
...