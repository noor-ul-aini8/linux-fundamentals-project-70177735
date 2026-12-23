#!/usr/bin/env bash
# healthcheck.sh - Probe the running site's /health.txt endpoint.
# Exit codes: 0 healthy (HTTP 200) | 1 unhealthy (any other result)
set -u

URL="${HEALTH_URL:-http://localhost/health.txt}"
LOG_DIR="${HOME}/logs"
LOG_FILE="${LOG_DIR}/healthcheck.log"

mkdir -p "$LOG_DIR"
TS="$(date '+%Y-%m-%d %H:%M:%S')"

if ! command -v curl >/dev/null 2>&1; then
    echo "ERROR: curl is not installed." >&2
    echo "${TS} FAIL curl-missing ${URL}" >> "$LOG_FILE"
    exit 1
fi

HTTP_CODE="$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 "$URL" || true)"
HTTP_CODE="${HTTP_CODE:-000}"

if [ "$HTTP_CODE" = "200" ]; then
    echo "${TS} OK ${HTTP_CODE} ${URL}" >> "$LOG_FILE"
    echo "Healthcheck OK (${HTTP_CODE}) at ${URL}"
    exit 0
else
    echo "${TS} FAIL ${HTTP_CODE} ${URL}" >> "$LOG_FILE"
    echo "ERROR: healthcheck failed (HTTP ${HTTP_CODE}) at ${URL}" >&2
    exit 1
fi
