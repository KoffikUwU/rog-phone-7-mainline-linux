#!/bin/sh
# Trigger fast Wi-Fi reconnect immediately after deep sleep resume
case "$1" in
  post)
    (sleep 1; nmcli device wifi rescan ifname wlp1s0 2>/dev/null || true) &
    ;;
esac
