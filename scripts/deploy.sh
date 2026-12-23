#!/usr/bin/env bash
# deploy.sh - Build and (re)deploy the Nginx container for the semester project.
# Usage: ./deploy.sh [image_tag]
# Exit codes: 0 OK | 1 usage/env | 2 build failed | 3 run failed | 4 healthcheck failed
set -euo pipefail

IMAGE_NAME="noorulain-site"
IMAGE_TAG="${1:-v1.0.0}"
CONTAINER_NAME="noorulain-site"
PORT="80"

# Resolve project root (parent of scripts/)
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

# Input / environment checks
if ! command -v docker >/dev/null 2>&1; then
    echo "ERROR: docker is not installed or not in PATH." >&2
    exit 1
fi
if [ ! -f "$PROJECT_DIR/Dockerfile" ]; then
    echo "ERROR: Dockerfile not found at $PROJECT_DIR/Dockerfile" >&2
    exit 1
fi

echo "[1/4] Building image: ${IMAGE_NAME}:${IMAGE_TAG}"
if ! docker build -t "${IMAGE_NAME}:${IMAGE_TAG}" -t "${IMAGE_NAME}:latest" "$PROJECT_DIR"; then
    echo "ERROR: docker build failed." >&2
    exit 2
fi

echo "[2/4] Stopping and removing any previous container named ${CONTAINER_NAME}"
if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    docker stop "${CONTAINER_NAME}" >/dev/null 2>&1 || true
    docker rm "${CONTAINER_NAME}" >/dev/null 2>&1 || true
fi

echo "[3/4] Starting new container ${CONTAINER_NAME} on port ${PORT}"
if ! docker run -d \
    --name "${CONTAINER_NAME}" \
    --restart unless-stopped \
    -p "${PORT}:80" \
    "${IMAGE_NAME}:${IMAGE_TAG}"; then
    echo "ERROR: docker run failed." >&2
    exit 3
fi

echo "[4/4] Running healthcheck"
sleep 2
if ! "$SCRIPT_DIR/healthcheck.sh"; then
    echo "ERROR: healthcheck failed after deploy." >&2
    exit 4
fi

echo "Deploy OK: ${IMAGE_NAME}:${IMAGE_TAG} running as ${CONTAINER_NAME} on port ${PORT}."
exit 0
