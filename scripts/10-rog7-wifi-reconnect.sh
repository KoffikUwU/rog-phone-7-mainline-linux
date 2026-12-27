#!/bin/sh
# Wait for ath12k wlp1s0 to finish reload after deep sleep, then reconnect immediately
case "$1" in
  post)
    (
      for _ in 1 2 3 4 5 6 7 8; do
        [ -d /sys/class/net/wlp1s0 ] && break
        sleep 0.5
      done
      sleep 1
      nmcli device connect wlp1s0 2>/dev/null || nmcli device wifi rescan ifname wlp1s0 2>/dev/null || true
    ) &
    ;;
esac
