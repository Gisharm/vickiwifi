# Deploy vickiwifi on Oracle Cloud Always Free

This folder prepares `vickiwifi` (PHPNuxBill) for one Oracle Cloud Ubuntu VM using Docker Compose:

- `app` — PHP 8.3 + Apache
- `mysql` — MySQL 8.0, private to the Docker network
- `caddy` — public HTTPS reverse proxy with automatic Let's Encrypt certificates

The database is imported automatically on first start, and a first admin account is created from `.env`.

---

## 1. Create the Oracle VM

If you do not have an Oracle account, sign up at <https://signup.oraclecloud.com>. You need a real credit/debit card for identity verification, and you must choose your **home region** carefully because it cannot be changed later.

In the OCI console:

1. **Compute → Instances → Create instance**
2. Name: `vickiwifi`
3. Image: **Ubuntu 24.04**
4. Shape:
   - Preferred: `VM.Standard.A1.Flex` — **2 OCPU / 12 GB** total (Always Free allowance)
   - Fallback: `VM.Standard.E2.1.Micro` — 1 OCPU / 1 GB
5. Boot volume: **50 GB**
6. Assign a **public IPv4 address** and add your SSH public key
7. Open ingress ports in the VCN security list:
   - TCP `22` from your own IP
   - TCP `80` from `0.0.0.0/0`
   - TCP `443` from `0.0.0.0/0`
   - UDP `443` from `0.0.0.0/0` is optional, for HTTP/3

If Oracle says **out of host capacity**, try another availability domain or the AMD micro shape. A1 capacity comes and goes.

Point a DNS `A` record at the public IP before starting Caddy, for example:

```text
billing.example.com -> YOUR_VM_PUBLIC_IP
```

If you do not own a domain, use a free DDNS hostname (for example DuckDNS) or a subdomain you control. Caddy cannot issue a public certificate for a bare IP address. If you use Cloudflare, set the record to **DNS only** (grey cloud) until the certificate has been issued.

SSH in:

```bash
ssh ubuntu@YOUR_VM_PUBLIC_IP
```

Open the host firewall as well:

```bash
sudo ufw allow OpenSSH
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw allow 443/udp
sudo ufw --force enable
```

On the 1 GB AMD micro shape, add swap before building:

```bash
sudo fallocate -l 2G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
```

---

## 2. Install Docker

```bash
sudo apt update
sudo apt install -y ca-certificates curl gnupg
sudo install -m 0755 -d /etc/apt/keyrings

curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
  | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg

echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
  | sudo tee /etc/apt/sources.list.d/docker.list >/dev/null

sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo usermod -aG docker "$USER"
```

Log out and back in, or run `newgrp docker`, then verify:

```bash
docker run --rm hello-world
docker compose version
```

---

## 3. Deploy

```bash
git clone https://github.com/Gisharm/vickiwifi.git
cd vickiwifi
bash deploy/oracle/setup.sh
```

The first run creates `deploy/oracle/.env` with random MySQL and admin passwords, then stops so you can set the domain:

```bash
nano deploy/oracle/.env
```

Set at least:

```dotenv
DOMAIN=billing.example.com
ACME_EMAIL=you@example.com
```

Then run it again:

```bash
bash deploy/oracle/setup.sh
```

The script will:

- build the PHP/Apache image
- start MySQL and import `install/phpnuxbill.sql`
- create the first admin account
- start Caddy and request a TLS certificate
- install the PHPNuxBill cron jobs on the host

It prints the admin URL, username, and generated password at the end. **Save that password now.**

---

## 4. Finish setup

Open:

```text
https://billing.example.com/admin
```

Log in and immediately change the admin password. Then configure:

- **Settings** — company name, currency, timezone, logo
- **Routers** — add your Mikrotik router
- **Payment gateway** — configure M-Pesa or your gateway
- **Packages / Plans** — create your hotspot or PPPoE plans

For the M-Pesa plugin, the callback URL is:

```text
https://billing.example.com/?_route=callback/mpesa
```

Keep the router API private. The Oracle VM must be able to reach the router (VPN, WireGuard, or a controlled port forward). Do not expose Mikrotik API/SSH directly to the public internet.

---

## 5. Cron jobs

`setup.sh` installs:

```text
/etc/cron.d/nuxbill
```

It runs:

- `system/cron.php` every 5 minutes
- `system/cron_reminder.php` every day at 07:00

Logs:

```bash
sudo tail -f /var/log/nuxbill-cron.log
```

---

## 6. Update

```bash
cd ~/vickiwifi
bash deploy/oracle/backup.sh
bash deploy/oracle/update.sh
```

`update.sh` pulls the latest code, rebuilds the app image, and restarts the stack. If a release requires a database migration, check the project release notes / `install/update.php`; Docker does not guess migrations.

---

## 7. Backup

```bash
cd ~/vickiwifi
bash deploy/oracle/backup.sh
```

The archive is written to `deploy/oracle/backups/` and contains a MySQL dump plus all persistent application data: uploads, pages, plugins, payment gateways, language/device files, themes, and UI customizations. It does not contain `deploy/oracle/.env`; keep a separate copy of that file.

Copy backups off the VM:

```bash
scp ubuntu@YOUR_VM_PUBLIC_IP:~/vickiwifi/deploy/oracle/backups/*.tgz ./
```

---

## 8. Important notes

- `.env` is ignored by Git. Keep it private.
- MySQL is not published to the host; only Caddy exposes ports 80/443.
- Caddy blocks `/install`, deployment files, page templates, cache files, SMS OTP files, and generated invoices. Use `update.sh` for code updates; the admin **Update Database** action can still be used when a release needs migrations.
- MySQL environment values are applied only when the `mysql_data` volume is first created. Changing them later requires updating MySQL manually or recreating the volume, which deletes the database.
- If you change `ADMIN_USERNAME`, `ADMIN_PASSWORD`, or `ADMIN_FULLNAME` in `.env` after the first database initialization, it does **not** update the existing admin row in MySQL.
- If you change `DOMAIN`, Caddy will request a new certificate automatically after restart.
- The first admin password in MySQL is stored as a SHA1 hash, matching PHPNuxBill's login code.
- The container entrypoint seeds `notifications.default.json`, `user.default.jpg`, and the default `pages_template/` files the first time it starts. These are required for the voucher, email, and legal pages but were missing from this fork.

### Reset the admin password manually

```bash
cd ~/vickiwifi/deploy/oracle
set -a; . ./.env; set +a
HASH=$(printf '%s' 'NEW-PASSWORD-HERE' | sha1sum | awk '{print $1}')
docker exec -e MYSQL_PWD="$MYSQL_ROOT_PASSWORD" nuxbill-mysql \
  mysql -u root "$MYSQL_DATABASE" \
  -e "UPDATE tbl_users SET password='$HASH' WHERE username='$ADMIN_USERNAME';"
```

### Troubleshooting

```bash
cd ~/vickiwifi/deploy/oracle
docker compose -f compose.yaml ps
docker compose -f compose.yaml logs --tail=100 app
docker compose -f compose.yaml logs --tail=100 mysql
docker compose -f compose.yaml logs --tail=100 caddy
```

A certificate will not be issued until DNS points at the VM and ports 80/443 are reachable from the internet.

To confirm the app is up:

```bash
curl -I https://billing.example.com/
```
