# Security

This document describes security considerations for this backup project.

## Do not commit secrets

Never commit:

```text
.env
*.env
rclone.conf
tokens
passwords
client secrets
refresh tokens
private keys
backup artifacts
```

## rclone config

`rclone.conf` may contain OAuth tokens or refresh tokens.

Keep it outside the repository.

Recommended example path:

```text
/home/your-user/.config/rclone/rclone.conf
```

## Environment file

The real environment file should not be committed.

Recommended location:

```text
/etc/taiga-backup/backup.env
```

The repository only includes:

```text
examples/backup.env.example
```

## PostgreSQL backup

Do not copy PostgreSQL data files directly while the database is running.

Use a logical dump:

```text
pg_dump
```

## Remote validation

This project uses:

```bash
rclone check --size-only
```

This validates remote files by size.

It is not a cryptographic checksum validation.

Local backup artifacts include:

```text
SHA256SUMS
```

## Backup artifacts

Do not commit generated backups:

```text
*.tar.gz
*.sql.gz
SHA256SUMS
manual-*/
weekly-*/
```

## Before publishing

Before committing or pushing, run:

```bash
grep -RniE 'password|passwd|secret|token|client_id|client_secret|refresh_token|access_token|rclone.conf|\.env' . || true
```

Review the output manually.

Some matches are expected in documentation and example files, but real values must not appear.
