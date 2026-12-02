#!/usr/bin/env bash
set -euo pipefail

APP_ROOT=/var/www/html
SEED_DIR=/usr/local/share/nuxbill

writable_dirs=(
    "$APP_ROOT/pages"
    "$APP_ROOT/system/cache"
    "$APP_ROOT/system/uploads"
    "$APP_ROOT/system/uploads/photos"
    "$APP_ROOT/system/uploads/sms"
    "$APP_ROOT/system/uploads/invoices"
    "$APP_ROOT/system/plugin"
    "$APP_ROOT/system/paymentgateway"
    "$APP_ROOT/ui/compiled"
    "$APP_ROOT/ui/cache"
    "$APP_ROOT/ui/ui_custom"
    "$APP_ROOT/ui/themes"
    "$APP_ROOT/system/lan"
    "$APP_ROOT/system/devices"
)

for dir in "${writable_dirs[@]}"; do
    mkdir -p "$dir"
done

# Seed the editable pages (voucher, email, legal pages) without overwriting
# changes the administrator has already made.
if [ -d "$APP_ROOT/pages_template" ]; then
    cp -a -n "$APP_ROOT/pages_template/." "$APP_ROOT/pages/" 2>/dev/null || true
fi

# These files are required by the app but are not tracked in this fork.
if [ ! -f "$APP_ROOT/system/uploads/notifications.default.json" ]; then
    cp "$SEED_DIR/notifications.default.json" "$APP_ROOT/system/uploads/notifications.default.json"
fi
if [ ! -f "$APP_ROOT/system/uploads/user.default.jpg" ]; then
    cp "$SEED_DIR/user.default.jpg" "$APP_ROOT/system/uploads/user.default.jpg"
fi

chown -R www-data:www-data "${writable_dirs[@]}"

exec apache2-foreground
