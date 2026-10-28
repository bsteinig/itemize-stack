# Automated Azure backups

Itemize can create a consistent PostgreSQL and media snapshot and upload it to
Azure Blob Storage on a daily, weekly, or monthly cron schedule. The backup
contains:

- a custom-format PostgreSQL dump;
- the complete `itemize-media` Docker volume;
- a manifest with the application image, PostgreSQL image and version, database
  name, and source volume;
- a SHA-256 checksum uploaded beside the archive.

The application container is stopped while PostgreSQL and media are captured so
the two parts represent the same point in time. It is restarted before the
archive uploads to Azure. On a typical deployment, user-visible downtime is
limited to the local dump and archive duration.

New ingestion photos and crop previews are no longer written to the media volume,
but historical media is deliberately preserved. Continue backing up the complete
database/media pair; do not remove the media volume or change restore mappings.
Temporary non-image review records may be present in a database snapshot. Live
review cleanup does not remove them from existing backups; their retention follows
the archive policy below. The processing/retention boundary is documented in
[deployment guidance](deployment.md#photo-processing-and-temporary-review-retention).

## Requirements

- Linux host running the production Compose stack from
  `docker-compose.prod.yml`
- bundled `itemize-postgres` database and `itemize-media` volume
- Docker, Bash, cron, `flock`, `tar`, and `sha256sum`
- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli)
- an Azure Storage account key
- temporary local disk space for roughly the uncompressed database and media
  plus the compressed final archive

External PostgreSQL providers are not supported by this first backup
implementation.

## Install

From the Itemize repository on the production host:

```bash
sudo ./scripts/install_azure.sh
```

The installer asks for the Azure account, private blob container, account key,
schedule, retention count, and Docker resource names. It creates the container
if necessary and installs:

| Path | Purpose |
| --- | --- |
| `/usr/local/sbin/itemize-backup-azure` | Backup executable |
| `/etc/itemize-azure-backup.env` | Root-only configuration and Azure key |
| `/etc/cron.d/itemize-azure-backup` | Cron schedule |
| `/var/log/itemize-azure-backup.log` | Cron output |
| `/var/lib/itemize-azure-backup` | Temporary archives and failed uploads |

Schedules run at 03:30 in the host's timezone:

| Choice | Cron schedule |
| --- | --- |
| `daily` | Every day |
| `weekly` | Every Sunday |
| `monthly` | The first day of every month |

Run the first backup immediately rather than waiting for cron:

```bash
sudo /bin/bash -c \
  '. /etc/itemize-azure-backup.env && /usr/local/sbin/itemize-backup-azure'
```

Then verify both the archive and checksum exist:

```bash
sudo /bin/bash -c '
  . /etc/itemize-azure-backup.env
  az storage blob list \
    --account-name "$AZURE_STORAGE_ACCOUNT" \
    --auth-mode key \
    --container-name "$AZURE_STORAGE_CONTAINER" \
    --prefix itemize-backup- \
    --query "[].{name:name,size:properties.contentLength}" \
    --output table
'
```

Backups use UTC timestamps such as
`itemize-backup-20260918T103000Z.tar.gz`. The retention count applies to
complete archive blobs; each expired archive and its checksum are deleted
together. If an upload fails, the local archive is retained under
`/var/lib/itemize-azure-backup` and the cron run exits with an error.

Monitor `/var/log/itemize-azure-backup.log` and free disk space. For protection
against accidental or malicious deletion through the same storage credentials,
enable Azure Blob soft delete or an immutable retention policy independently.
Keep the Itemize production `.env` in a password manager or another secure
backup; secrets are deliberately excluded from cloud archives.

## Restore

Test this procedure periodically on a separate host. A restore replaces the
database and must use the matching media snapshot. Do not restore only one half.

1. Create a protected working directory and download an archive and checksum:

   ```bash
   set -euo pipefail
   umask 077
   RESTORE_DIR="$(mktemp -d "$PWD/itemize-restore.XXXXXX")"
   BACKUP_NAME="itemize-backup-YYYYMMDDTHHMMSSZ.tar.gz"
   export RESTORE_DIR BACKUP_NAME

   sudo /bin/bash -c "
     . /etc/itemize-azure-backup.env
     az storage blob download \
       --account-name \"\$AZURE_STORAGE_ACCOUNT\" \
       --auth-mode key \
       --container-name \"\$AZURE_STORAGE_CONTAINER\" \
       --name '$BACKUP_NAME' \
       --file '$RESTORE_DIR/$BACKUP_NAME' \
       --only-show-errors
     az storage blob download \
       --account-name \"\$AZURE_STORAGE_ACCOUNT\" \
       --auth-mode key \
       --container-name \"\$AZURE_STORAGE_CONTAINER\" \
       --name '$BACKUP_NAME.sha256' \
       --file '$RESTORE_DIR/$BACKUP_NAME.sha256' \
       --only-show-errors
     chown '$(id -u):$(id -g)' '$RESTORE_DIR/'*
   "

   (
     cd "$RESTORE_DIR"
     sha256sum -c "$BACKUP_NAME.sha256"
     tar -xzf "$BACKUP_NAME"
     cat manifest.txt
   )
   ```

2. Review `manifest.txt`. Confirm the archive format is
   `itemize-azure-backup-v1` and arrange to run the recorded application image
   if the current release has incompatible database migrations.

3. Stop Itemize and stage media in a new, empty volume. Do not overwrite the
   current media volume:

   ```bash
   docker stop itemize-stack

   RESTORE_VOLUME="itemize-media-restore-$(date -u +%Y%m%dT%H%M%SZ)"
   export RESTORE_VOLUME
   docker volume create "$RESTORE_VOLUME"
   docker run --rm --user 0:0 \
     --entrypoint /bin/sh \
     --volume "$RESTORE_DIR:/restore:ro" \
     --volume "$RESTORE_VOLUME:/target" \
     postgres:16-alpine \
     -c 'set -eu
         test -z "$(ls -A /target)"
         tar -xf /restore/media.tar -C /target
         chown -R 1001:1001 /target'
   ```

4. Replace the bundled database from the custom-format dump:

   ```bash
   docker exec itemize-postgres sh -c \
     'dropdb --if-exists -U "$POSTGRES_USER" "$POSTGRES_DB" &&
      createdb -U "$POSTGRES_USER" "$POSTGRES_DB"'
   docker exec -i itemize-postgres sh -c \
     'pg_restore -U "$POSTGRES_USER" -d "$POSTGRES_DB" \
       --no-owner --no-privileges' \
     < "$RESTORE_DIR/database.dump"
   ```

5. Point Compose at the staged media volume with a temporary override, validate
   the rendered configuration, and start Itemize:

   ```bash
   cat >"$RESTORE_DIR/restore.compose.yml" <<'EOF'
   volumes:
     itemize-media:
       name: ${ITEMIZE_RESTORE_VOLUME:?Set ITEMIZE_RESTORE_VOLUME}
   EOF

   export ITEMIZE_RESTORE_VOLUME="$RESTORE_VOLUME"
   docker compose \
     -f docker-compose.prod.yml \
     -f "$RESTORE_DIR/restore.compose.yml" \
     config --quiet
   docker compose \
     -f docker-compose.prod.yml \
     -f "$RESTORE_DIR/restore.compose.yml" \
     up -d
   ```

Verify representative items, image URLs, login, and a new upload before
removing the pre-restore database or media volume. Keep using the override until
you deliberately make the restored volume the production volume.

## Change or remove the schedule

Rerun `sudo ./scripts/install_azure.sh` to replace the configuration and cron
schedule. To remove local scheduling and credentials:

```bash
sudo ./scripts/uninstall_azure.sh
```

Uninstalling preserves Azure blobs, the local log, and any failed-upload
archives.
