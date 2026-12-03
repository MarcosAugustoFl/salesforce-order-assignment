# AI workflow and harness

## How the AI was actually used
The solution was built with an AI coding assistant (Claude Code) on 2026-11-26; the live-testing tools and documentation were refined over the following days:

1. **Spec review and clarifying questions.** The assistant read the exercise and the Orders API spec and asked ten questions before writing code. I answered them (data model naming, endpoint exposure, what to show, backfill, secret storage, testing, how to explain the work).
2. **Plan.** The assistant proposed an architecture; I adjusted it (for example, choosing an authenticated endpoint, keeping an event history for agents, adding a backfill because there's no `order.created` event).
3. **Build in small steps, deploying early.** Data model first, deployed to the Developer Edition org to catch metadata errors; then Apex layer by layer; tests; simulation scripts.
4. **Verify against the real org.** Every step was deployed and run in the org: 32 tests, the spec's sample sequence, and live curl requests (duplicates, late events, tampered bodies).
5. **Review and iterate.** I reviewed the code and the decisions, asked for changes (README structure, live-testing tools), and prepared to explain every part.

## What is in this folder, and when it was written
**Important:** during the build, the spec, plan and rules lived in the conversation with the assistant, not in files. After reviewers asked for the harness (2026-12-03), I wrote them down:

| File | What it is | Provenance |
|---|---|---|
| [`spec.md`](spec.md) | The requirements and the answers I gave to the assistant's clarifying questions | Reconstructed from the planning conversation |
| [`plan.md`](plan.md) | The architecture and the build sequence as executed, including problems found along the way | Reconstructed from the build conversation |
| [`../../CLAUDE.md`](../../CLAUDE.md) | Rules and context for AI assistants in this repo | Rules given in conversation, now written down |
| [`../../.claude/settings.json`](../../.claude/settings.json) + [`../../.claude/hooks/`](../../.claude/hooks/) | A Claude Code hook that blocks `sf` commands aimed at any org other than `order-assignment` | New; enforces a rule that was followed manually |
| [`../../.githooks/pre-commit`](../../.githooks/pre-commit) | Secret scan on staged changes | New |
| [`../../.githooks/pre-push`](../../.githooks/pre-push) | Runs the Apex tests before a push | New; tests were run manually during the build |

Going forward, these files are the working harness: new work starts from `spec.md` and `plan.md`, follows `CLAUDE.md`, and the hooks enforce the rules.

## Enabling the hooks
```bash
git config core.hooksPath .githooks     # git hooks: secret scan (commit) and Apex tests (push)
```
The Claude Code hook is picked up automatically from `.claude/settings.json` when Claude Code runs in this repo.

Skip the tests on a push only when you know why: `SKIP_APEX_TESTS=1 git push`.
