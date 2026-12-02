#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

if ! command -v docker >/dev/null 2>&1; then
    echo "ERROR: Docker is not installed. See deploy/oracle/README.md." >&2
    exit 1
fi

if [ ! -f .env ]; then
    echo "ERROR: $SCRIPT_DIR/.env not found. Run setup.sh first." >&2
    exit 1
fi

set -a
# shellcheck disable=SC1091
. ./.env
set +a

[ -n "${MYSQL_ROOT_PASSWORD:-}" ] || { echo "ERROR: MYSQL_ROOT_PASSWORD is empty in .env" >&2; exit 1; }
[ -n "${MYSQL_DATABASE:-}" ] || { echo "ERROR: MYSQL_DATABASE is empty in .env" >&2; exit 1; }

mkdir -p backups
STAMP="$(date +%Y%m%d-%H%M%S)"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

echo "==> Dumping database"
docker exec -e MYSQL_PWD="$MYSQL_ROOT_PASSWORD" nuxbill-mysql \
    mysqldump -u root --single-transaction --routines --triggers "$MYSQL_DATABASE" \
    > "$WORK_DIR/database.sql"

echo "==> Copying persistent app data from the container"
docker cp nuxbill:/var/www/html/system/uploads "$WORK_DIR/uploads"
docker cp nuxbill:/var/www/html/pages "$WORK_DIR/pages"
docker cp nuxbill:/var/www/html/system/plugin "$WORK_DIR/plugins"
docker cp nuxbill:/var/www/html/system/paymentgateway "$WORK_DIR/gateways"
docker cp nuxbill:/var/www/html/system/lan "$WORK_DIR/lan"
docker cp nuxbill:/var/www/html/system/devices "$WORK_DIR/devices"
docker cp nuxbill:/var/www/html/ui/themes "$WORK_DIR/themes"
docker cp nuxbill:/var/www/html/ui/ui_custom "$WORK_DIR/ui_custom"

echo "==> Writing archive"
tar -czf "backups/nuxbill-$STAMP.tgz" -C "$WORK_DIR" \
    database.sql uploads pages plugins gateways lan devices themes ui_custom

echo "Created backups/nuxbill-$STAMP.tgz"
