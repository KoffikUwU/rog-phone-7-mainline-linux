#!/bin/sh
for _ in $(seq 1 40); do
    [ -c /dev/fastrpc-adsp ] && exit 0
    sleep 0.5
done
exit 0
