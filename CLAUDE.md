# CLAUDE.md: context and rules for AI assistants in this repo

> **Provenance:** this file was added on 2026-12-03, after the initial build (2026-11-26), in response to reviewer feedback. It writes down the rules and context that were given to the assistant in conversation during the build. See [`docs/ai/README.md`](docs/ai/README.md).

## What this project is
A Salesforce integration (SFDX source format) that receives order status webhooks from an external **Orders** system and keeps Salesforce current, so a CX user can see each Account's orders, lines and event history.

- Requirements: [`docs/ai/spec.md`](docs/ai/spec.md)
- Architecture and build steps: [`docs/ai/plan.md`](docs/ai/plan.md)
- Design details: [`docs/DESIGN.md`](docs/DESIGN.md)

## Hard rules
1. **Only deploy to the Developer Edition org with alias `order-assignment`.** Never target a customer or employer org (the exercise forbids it). The project's default org is set to `order-assignment`; don't pass a different `--target-org`. A hook enforces this (`.claude/hooks/guard-target-org.sh`).
2. **No secrets in source.** Exception: the exercise's fixture webhook secret (`orders-takehome-2026`) in Custom Metadata. Never commit access tokens, consumer secrets, or the generated Postman environment (`scripts/postman/local-*.postman_environment.json`). A pre-commit hook scans for these (`.githooks/pre-commit`).
3. **Tests must pass before pushing.** A pre-push hook runs the Apex tests (`.githooks/pre-push`).
4. **Explain decisions.** The developer must be able to explain every line. Prefer simple, well-commented code over clever code, and record decisions and tradeoffs in `docs/DESIGN.md` or the README.

## Commands
```bash
sf project deploy start --source-dir force-app          # deploy (default org: order-assignment)
sf apex run test --test-level RunLocalTests --result-format human --code-coverage
sf apex run --file scripts/apex/simulate-sample-events.apex   # simulate the spec's events
./scripts/curl/send-event.sh <status> <occurredAt> [orderId] [eventId]
./scripts/show-state.sh
sf apex run --file scripts/apex/reset-demo-data.apex          # reset demo data
```
Older CLIs print a harmless `Missing message metadata.transfer:Finalizing` after deploys; confirm with `sf project deploy report`.

## Architecture conventions
- **One responsibility per class:** HTTP in (`OrdersWebhookResource`) → domain (`OrderEvent`, `OrderStatus`) → service (`OrderEventService`) → HTTP out (`OrdersApiClient`) → persistence (`ExternalOrderWriter`) → async (`OrderDetailsSyncJob`, `AccountOrdersBackfillJob`).
- **One ordering rule:** every writer decides "which information wins" with `OrderStatus.supersedes()`. Don't add another.
- **Bulk-safe:** services take lists; no SOQL or DML inside loops.
- **No callouts in the webhook.** Callouts happen in Queueables, and always **before** any DML in the same transaction.
- **Idempotency** comes from unique external IDs (`Event_Id__c`, `Order_Id__c`, `Line_Key__c`), not only from code checks.
- **Sharing:** integration services are `without sharing` (they must see every record); user-facing Apex is `with sharing` + `WITH USER_MODE`.
- **Secrets:** outbound credentials live in the `Orders_API` Named/External Credential; the inbound HMAC secret lives in protected Custom Metadata (Apex can't read Named Credential secrets).

## Testing conventions
- Mock every callout with `OrdersApiMock`; there is no live Orders service.
- Use `OrdersTestData` builders; send webhook requests through `OrdersTestData.post()` so the real handler and signature check run.
- Queued jobs run when a test ends; set a mock in any test that applies an event.
- Apex tests can't chain Queueables; assert on `QueueableChain.captured` instead.

## Git workflow
- Work on a feature branch, open a PR, merge with a merge commit (keep the branch).
- Small, focused commits with conventional prefixes (`feat:`, `test:`, `docs:`, `chore:`).
- Enable the repo hooks once per clone: `git config core.hooksPath .githooks`.
