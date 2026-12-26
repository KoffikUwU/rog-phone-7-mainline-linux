#!/bin/sh
for _ in $(seq 1 30); do
    if qrtr-lookup 2>/dev/null | grep -qE "^[[:space:]]*400[[:space:]]"; then
        sleep 1
        exit 0
    fi
    sleep 1
done
exit 0
