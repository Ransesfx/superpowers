#!/bin/bash
#
# SessionStart hook for Claude Code on the web.
#
# Installs the only npm dependency this repo needs to make tests runnable
# (the brainstorm-server suite depends on `ws`). Everything else the repo
# tests against (jq, git, node, python3) is already present in the remote
# container image, so we don't reinstall them.
#
# Local sessions skip this hook (only runs when CLAUDE_CODE_REMOTE=true).
# Synchronous: the session waits until deps are ready so the agent can run
# tests immediately without races.
#
set -euo pipefail

# Local sessions: nothing to do, exit clean.
if [ "${CLAUDE_CODE_REMOTE:-}" != "true" ]; then
    exit 0
fi

REPO_ROOT="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "$0")/../.." && pwd)}"

# Brainstorm-server tests need `ws`. Idempotent: npm install is a no-op
# when node_modules is already in sync with package-lock.json.
if [ -f "$REPO_ROOT/tests/brainstorm-server/package.json" ]; then
    echo "[session-start] installing brainstorm-server test deps..." >&2
    (cd "$REPO_ROOT/tests/brainstorm-server" && npm install --no-audit --no-fund --loglevel=error)
fi

echo "[session-start] done" >&2
