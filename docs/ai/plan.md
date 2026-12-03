# Plan: architecture and build sequence

> **Provenance:** reconstructed on 2026-12-03 from the conversation of 2026-11-26. The architecture section is the plan agreed before coding; the build log records what actually happened, including mistakes the deploys and tests caught.

## Architecture (agreed before coding)
```
POST /services/apexrest/orders/events
  → verify HMAC of the raw body            (401 if bad)
  → parse and validate                      (400 if invalid)
  → record the event; a duplicate id returns 200 and changes nothing
  → apply the status only if newer; upsert the order and Account by external ID
  → return 200 quickly                      (sender times out at 10s)
  → Queueable fetches amount, participant, lines and the account name
    through a Named Credential, so no callout happens inside the request
"Sync Orders" button on Account → Queueable pages through GET /accounts/{id}/orders
```

### Data model
- `External_Order__c` (master-detail → Account): status, **status-as-of** (the ordering guard), last event id, amount, currency, participant, Orders dates, details-synced-at, sync error.
- `External_Order_Line__c` (master-detail → order): unique key `orderId:lineId`.
- `External_Order_Event__c` (master-detail → order): **unique `Event_Id__c`** (idempotency), outcome (Applied / Ignored), delivery count, raw payload.
- Account fields: unique `Orders_Account_Id__c` (match key), friendly id, Orders status, synced-at.

### Key rules
- **Ordering:** newer timestamp wins; on a tie, the status further along the lifecycle wins. The same rule for events and API data.
- **Concurrency:** lock existing orders `FOR UPDATE`.
- **No callouts in the webhook;** callouts before DML in async jobs; ≤ 40 callouts per run; 429 → reschedule after `Retry-After`.

## Build sequence (as executed)
| Step | What | Verified by |
|---|---|---|
| 1 | Project scaffold; connect the new Developer Edition org as the project default | `sf org display` |
| 2 | Data model: 3 objects, Account fields, settings type, External Order layout | Deployed alone, to catch metadata errors early |
| 3 | Account layout: retrieve from the org, add the Orders section, related list and Sync button | Retrieved, edited, deployed |
| 4 | Apex core: `JsonReader`, config, signature verifier, `OrderStatus`, `OrderEvent`, `OrderEventService`, webhook | Deploy (compile) |
| 5 | Outbound: `OrdersApiClient`, `ExternalOrderWriter`, `OrderDetailsSyncJob`, `AccountOrdersBackfillJob`, `QueueableChain` | Deploy |
| 6 | UI: controller, headless LWC quick action; Named/External Credential; permission sets | Deploy |
| 7 | Tests: helpers, mock, 5 test classes | 32 tests run in the org |
| 8 | Simulation: anonymous Apex (verbatim spec payloads), curl over HTTPS | Run against the org |
| 9 | README, design notes | Review |
| 10 | Live-testing tools: single-event script, state script, Postman collection with automatic signing | Run against the org |

## Deviations from the initial plan
- **Secret storage (Q8):** the plan was a Named Credential for the shared secret. Apex can't read Named or External Credential secrets (they're only injected into outbound callouts), so the inbound HMAC secret moved to **protected Custom Metadata**. The Named Credential is used for the outbound Orders API token.
- **Connected App (Q4):** new orgs restrict Connected App creation in favour of **External Client Apps**, and the consumer secret is generated per org. The OAuth app is therefore a documented manual step, not metadata.

## Problems caught along the way (and fixes)
| Caught by | Problem | Fix |
|---|---|---|
| Deploy | A parameter named `json` hid the `JSON` class (Apex is case-insensitive) | Renamed the parameter |
| Deploy | `description` not valid on Named/External Credential at API 62.0 | Removed |
| Deploy | Master-detail `relationshipOrder` can't change after the first deploy | Reverted to 0 |
| Deploy | Child-object permissions need Account permissions; View All on children needs View All on Account | Dropped View All/Modify All (services are `without sharing`); added Account read for agents |
| Deploy | Custom relationship in a subquery needs `__r` (`Lines__r`) | Fixed |
| Tests | Queued jobs run when a test ends → "TestMethod do not support Web service callouts" | Mock set in every test that applies an event |
| Tests | Controller uses `WITH USER_MODE`; the test user had no access to the new fields | Test now runs as a Standard User with `Orders_Agent`, as a real agent would |
| Tests | Callout count assertion counted the account call too | Count order calls only |
| Simulation | The spec's "out-of-order" sample event is for a different order, so it never conflicts | Added an explicit late event to the curl demo and tests |

## Left out on purpose
See the README section "What I left out / would do with more time".
