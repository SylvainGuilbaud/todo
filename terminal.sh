#!/bin/bash
# Open an IRIS terminal session in the todo-iris container.
# Usage: ./terminal.sh [namespace]   (default: TODO)

NAMESPACE=${1:-TODO}
CONTAINER="todo-iris"

if ! docker ps --format '{{.Names}}' | grep -qx "$CONTAINER"; then
    echo "Container $CONTAINER is not running (start it with ./up.sh)" >&2
    exit 1
fi

docker exec -it "$CONTAINER" iris session iris -U "$NAMESPACE"
