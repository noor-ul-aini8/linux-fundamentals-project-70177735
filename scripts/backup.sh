#!/usr/bin/env bash
# backup.sh - Create a timestamped tar.gz of site/ and retain only the last 3.
# Exit codes: 0 OK | 1 source missing | 2 archive failed
set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SOURCE_DIR="${PROJECT_DIR}/site"
BACKUP_DIR="${HOME}/backups"
LOG_DIR="${HOME}/logs"
LOG_FILE="${LOG_DIR}/backup.log"

mkdir -p "$BACKUP_DIR" "$LOG_DIR"
TS="$(date '+%Y-%m-%d_%H-%M-%S')"
ARCHIVE="${BACKUP_DIR}/site_${TS}.tar.gz"

if [ ! -d "$SOURCE_DIR" ]; then
    echo "ERROR: source directory not found: $SOURCE_DIR" >&2
    echo "$(date '+%F %T') FAIL source-missing $SOURCE_DIR" >> "$LOG_FILE"
    exit 1
fi

if ! tar -czf "$ARCHIVE" -C "$PROJECT_DIR" site; then
    echo "ERROR: failed to create archive $ARCHIVE" >&2
    echo "$(date '+%F %T') FAIL archive $ARCHIVE" >> "$LOG_FILE"
    exit 2
fi

echo "$(date '+%F %T') OK created $ARCHIVE" >> "$LOG_FILE"

# Keep only the 3 most recent site_*.tar.gz backups
cd "$BACKUP_DIR"
ls -1t site_*.tar.gz 2>/dev/null | tail -n +4 | while IFS= read -r OLD; do
    rm -f -- "$OLD"
    echo "$(date '+%F %T') PRUNED $OLD" >> "$LOG_FILE"
done

echo "Backup OK: $ARCHIVE"
exit 0
