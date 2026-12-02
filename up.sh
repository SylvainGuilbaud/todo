#!/bin/sh
# Start the stack. The one-shot permissions fix runs first and its container is removed afterwards.
set -e
cd "$(dirname "$0")"
docker compose run --rm --no-deps iris-init-perms
docker compose up -d "$@"
