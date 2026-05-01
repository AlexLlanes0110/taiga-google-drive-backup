# Restore

This document describes a basic PostgreSQL restore validation flow for a Taiga backup.

## Important

Test restores should be performed in a temporary PostgreSQL container or isolated environment.

Do not restore directly over production unless you have a tested recovery plan.

## Backup file

The database backup file has this format:

```text
taiga-db-YYYYMMDD-HHMMSS.sql.gz
```

## Create temporary PostgreSQL container

```bash
docker run -d \
  --name taiga-restore-test \
  -e POSTGRES_USER=taiga \
  -e POSTGRES_PASSWORD=taiga_test_password \
  -e POSTGRES_DB=taiga \
  postgres:12.3
```

## Restore database dump

```bash
zcat taiga-db-*.sql.gz | docker exec -i taiga-restore-test \
  psql -U taiga -d taiga
```

## Validate tables

```bash
docker exec taiga-restore-test psql -U taiga -d taiga -c "\dt" | head -n 40
```

## Remove temporary container

```bash
docker rm -f taiga-restore-test
```

## Notes

This validation only confirms that the PostgreSQL dump can be restored.

A full production restore should also include:

- Database restore.
- Media files restore.
- Static files restore.
- Configuration review.
- Service startup validation.
