# MVP 2 - Notifications

## Goal

Add success and failure notifications to the backup process.

The goal is to make backup status visible without manually checking logs.

## Possible channels

- SMTP email
- Generic webhook
- Telegram
- Discord
- Slack
- ntfy

## Suggested notification content

```text
Application:
Environment:
Result:
Backup ID:
Timestamp:
Remote destination:
Backup size:
Error:
```

## Success notification

A success notification should be sent only after:

- Database dump completed.
- Files were archived.
- Checksums were generated.
- Remote upload completed.
- Remote check completed.
- Retention completed.

## Failure notification

A failure notification should include:

- Failed step.
- Error message.
- Timestamp.
- Local backup path if available.

## Acceptance criteria

- A success notification is sent after a completed backup.
- A failure notification is sent when the backup fails.
- Secrets are not stored in the repository.
- Notification configuration is environment-based.
