# Taiga Google Drive Backup

Automated backups for Docker-based Taiga deployments using `pg_dump`, `rclone`, Google Drive and `systemd`.

This project provides a simple host-level backup workflow for self-hosted Taiga installations.

## Status

Current version:

```text
MVP 1 - Host-level backup automation
```

Roadmap:

```text
MVP 2 - Success/failure notifications
MVP 3 - Dockerized and portable backup runner
```

## Features

- PostgreSQL logical backup using `pg_dump`.
- Backup of Taiga `media` and `static` files.
- Backup of Docker stack configuration excluding secrets.
- SHA256 checksum generation.
- Google Drive upload using `rclone`.
- Remote copy verification using `rclone check --size-only`.
- Remote retention for weekly backups.
- `systemd` service and timer.

## Architecture

```text
systemd timer
   |
   v
systemd service
   |
   v
backup-taiga.sh
   |
   |-- docker exec pg_dump
   |-- tar/gzip files
   |-- tar/gzip config without secrets
   |-- sha256sum
   |-- rclone copy
   |-- rclone check --size-only
   |-- remote retention
   v
Google Drive
```

## Backup contents

Each backup creates a remote folder like:

```text
weekly-YYYYMMDD-HHMMSS/
```

With:

```text
SHA256SUMS
taiga-config-YYYYMMDD-HHMMSS.tar.gz
taiga-db-YYYYMMDD-HHMMSS.sql.gz
taiga-files-YYYYMMDD-HHMMSS.tar.gz
```

## What is intentionally excluded

PostgreSQL data directories should not be copied directly while the database is running.

The database is backed up using:

```text
pg_dump
```

Secrets are excluded from the configuration archive:

```text
.env
*.env
.git
```

Do not commit real secrets:

```text
rclone.conf
.env
tokens
passwords
client secrets
private keys
```

## Requirements

- Linux host
- Docker
- Taiga running with Docker
- `rclone`
- `systemd`
- `tar`
- `gzip`
- `sha256sum`
- `flock`

## Configuration

Copy the example environment file:

```bash
sudo mkdir -p /etc/taiga-backup
sudo cp examples/backup.env.example /etc/taiga-backup/backup.env
sudo nano /etc/taiga-backup/backup.env
```

Configure at least:

```bash
REMOTE_BASE="gdrive:Backups/Taiga"
RCLONE_CONFIG="/home/your-user/.config/rclone/rclone.conf"
TAIGA_DATA_DIR="/path/to/taiga/data"
TAIGA_CONFIG_DIR="/path/to/taiga/docker"
```

## Installation

Install the script:

```bash
sudo mkdir -p /opt/taiga-backup
sudo cp scripts/backup-taiga.sh /opt/taiga-backup/backup-taiga.sh
sudo chmod +x /opt/taiga-backup/backup-taiga.sh
```

Install systemd units:

```bash
sudo cp systemd/taiga-backup.service /etc/systemd/system/
sudo cp systemd/taiga-backup.timer /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now taiga-backup.timer
```

## Manual run

```bash
sudo systemctl start taiga-backup.service
```

## Logs

```bash
sudo journalctl -u taiga-backup.service -n 200 --no-pager
```

Live logs:

```bash
sudo journalctl -u taiga-backup.service -f
```

## Schedule

Default timer:

```text
Every Sunday at 00:00
```

Check next execution:

```bash
systemctl list-timers --all | grep taiga-backup
```

## Restore

See:

```text
docs/restore.md
```

## Security notes

See:

```text
docs/security.md
```

## Roadmap

### MVP 1

Implemented:

- Bash backup script.
- PostgreSQL dump.
- Files backup.
- Config backup without secrets.
- Google Drive upload.
- Remote retention.
- systemd automation.

### MVP 2

Planned:

- Email or webhook notifications.
- Success notification.
- Failure notification.
- Backup summary.

### MVP 3

Planned:

- Dockerfile.
- docker-compose example.
- Environment-based configuration.
- Portable deployment.
