# Spec: Order Status integration

> **Provenance:** reconstructed on 2026-12-03 from the planning conversation of 2026-11-26. During the build, this content lived in the conversation with the AI assistant, not in a file. Nothing here was changed to match the code after the fact; where the build deviated from the initial plan, [`plan.md`](plan.md) says so.

## Goal
"I want all of the order data in Salesforce, so my team never has to leave it." The CX team opens an Account and sees its orders and their status.

## Inputs
- **Orders API v1** (attached to the exercise; not hosted): `GET /accounts/{id}`, `GET /accounts/{id}/orders` (paged, 50), `GET /orders/{id}` (with lines). Bearer auth. **60 requests/minute**, `429` + `Retry-After`.
- **Events:** `order.inProgress | waitingForParticipant | sent | cleared | returned`, POSTed to our endpoint. **At-least-once, any order.** Retried 3 times on non-2xx or after 10s without a response, then the subscription is suspended.
- **Signature:** `Orders-Signature = hex(HMAC-SHA256(raw body, "orders-takehome-2026"))`.
- **Payload** carries only: event id, type, occurredAt, version, order id/friendly id, account id/friendly id. No amount, lines, participant, account name, or previous status.

## Functional requirements
| # | Requirement | Source |
|---|---|---|
| F1 | Receive events at an Apex REST endpoint | Exercise |
| F2 | Verify the HMAC of the raw body; reject failures | Exercise |
| F3 | Process each event once, even if delivered more than once | Exercise |
| F4 | Handle out-of-order arrival: **`occurredAt` (latest) is the source of truth** | My decision (initial observation) |
| F5 | **Keep a history of the events received**, visible to agents | My decision (initial observation) |
| F6 | There is no `order.created` event: **create orders on first sight, and provide a way to pull orders that never sent an event** (backfill) | My observation; backfill confirmed in Q6 |
| F7 | Account page shows its orders and status (standard related list is enough) | Exercise |
| F8 | **Show order lines** (and document it as an assumption) | My decision (Q5) |
| F9 | A documented way to simulate the sample events against the deployed code | Exercise |
| F10 | README section "Questions I would have asked" (question, assumption, why) | Exercise |

## Non-functional requirements
- Developer Edition org only; SFDX source format; `sf project deploy start`.
- Governor limits and bulk safety in scope; callouts mocked in tests.
- Respect the 10s sender timeout and the 60/min API limit.
- Code organization, separation of concerns, error handling and readability are scored.
- I must be able to explain every part: build step by step, with a design document.

## Clarifying questions asked by the assistant, and my answers
| # | Question | My answer |
|---|---|---|
| Q1 | Which GitHub repo? | `MarcosAugustoFl/salesforce-order-assignment` |
| Q2 | Which org? | A new Developer Edition org (alias `order-assignment`), not any existing org on my machine |
| Q3 | Standard `Order` or a custom object? | Custom object, named **"External Order"** |
| Q4 | Public Site or authenticated endpoint? | **Authenticated endpoint using a Connected App** (OAuth) |
| Q5 | Store order lines or skip them? | Show them; nobody said they're unwanted. **Document it as an assumption** |
| Q6 | Include a backfill ("Sync Orders")? | **Yes** |
| Q7 | Live mock server for callouts, or tests only? | **Tests only** |
| Q8 | Where to store the shared secret? | **I preferred a Named Credential** (see plan: changed during the build, because Apex can't read Named Credential secrets) |
| Q9 | Focused Apex tests plus anonymous Apex and curl simulation? | Yes |
| Q10 | Build step by step with explanations and a design document? | Yes; and provide the `sf` commands to deploy everything |

## Acceptance criteria
- The spec's sample sequence ends with `ord_77d1e9 = sent`, `ord_52ab10 = cleared`, `evt_001` processed once.
- A forged or tampered request is rejected and nothing is stored.
- An older event arriving late doesn't change the status, but is visible in the history.
- An Orders API outage never causes an event to be rejected; the status stays correct.
- All Apex tests pass in the org.
