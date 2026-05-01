# Operations

This document contains common operational commands for the Taiga backup system.

## Run backup manually

```bash
sudo systemctl start taiga-backup.service
```

## Check latest logs

```bash
sudo journalctl -u taiga-backup.service -n 200 --no-pager
```

## Follow logs live

```bash
sudo journalctl -u taiga-backup.service -f
```

## Check timer status

```bash
systemctl status taiga-backup.timer
```

## Check next scheduled execution

```bash
systemctl list-timers --all | grep taiga-backup
```

## List remote backups

```bash
rclone lsf "gdrive:Backups/Taiga" --dirs-only
```

Replace the remote path according to your `REMOTE_BASE`.

## Validate local temporary backup directory

```bash
ls -lah /var/backups/taiga
```

If the backup completed successfully, the temporary local backup directory should be removed after upload.

## Disable timer

```bash
sudo systemctl disable --now taiga-backup.timer
```

## Enable timer

```bash
sudo systemctl enable --now taiga-backup.timer
```
