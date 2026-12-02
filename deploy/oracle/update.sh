#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
cd "$SCRIPT_DIR"

if ! command -v docker >/dev/null 2>&1; then
    echo "ERROR: Docker is not installed. See deploy/oracle/README.md." >&2
    exit 1
fi

if [ ! -f .env ]; then
    echo "ERROR: $SCRIPT_DIR/.env not found. Run setup.sh first." >&2
    exit 1
fi

if docker compose version >/dev/null 2>&1; then
    COMPOSE=(docker compose -f compose.yaml)
elif command -v docker-compose >/dev/null 2>&1; then
    COMPOSE=(docker-compose -f compose.yaml)
else
    echo "ERROR: Docker Compose is not installed. See deploy/oracle/README.md." >&2
    exit 1
fi

if [ -d "$REPO_ROOT/.git" ]; then
    echo "==> Pulling latest code"
    git -C "$REPO_ROOT" pull --ff-only
fi

echo "==> Rebuilding app image"
"${COMPOSE[@]}" build --pull app

echo "==> Restarting stack"
"${COMPOSE[@]}" up -d

echo "==> Recent app logs"
"${COMPOSE[@]}" logs --tail=50 app
