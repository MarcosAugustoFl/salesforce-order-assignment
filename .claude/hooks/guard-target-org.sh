#!/usr/bin/env bash
# Claude Code PreToolUse hook: blocks Salesforce CLI commands that target any org other than the
# exercise's Developer Edition org. The exercise forbids using customer or employer orgs, and this
# machine has other orgs authorized, so this rule is enforced instead of trusted.
#
# Input: the tool call as JSON on stdin. Exit 2 = block (stderr is shown to the assistant).
ALLOWED_ORG="${ALLOWED_ORG:-order-assignment}"

python3 -c '
import json, re, shlex, sys
allowed = sys.argv[1]
command = json.load(sys.stdin).get("tool_input", {}).get("command", "")
if not re.search(r"(^|[\s;&|(])(sf|sfdx)\s", command):
    sys.exit(0)
try:
    tokens = shlex.split(command)
except ValueError:
    tokens = command.split()
targets = []
for i, tok in enumerate(tokens):
    if tok in ("--target-org", "-o", "-u", "--targetusername") and i + 1 < len(tokens):
        targets.append(tokens[i + 1])
    for prefix in ("--target-org=", "-o=", "target-org="):
        if tok.startswith(prefix):
            targets.append(tok[len(prefix):])
bad = [t for t in targets if t != allowed]
if bad:
    sys.stderr.write(
        "Blocked: this repo may only use the Developer Edition org \"%s\" (got: %s). "
        "The exercise forbids customer or employer orgs. Omit --target-org to use the project default.\n"
        % (allowed, ", ".join(bad)))
    sys.exit(2)
' "$ALLOWED_ORG"
