#!/bin/bash
# systemd starts this script for the current selected mode.
cd "$(dirname "$0")" || exit 1
bash auth_monitor.sh &
auth_pid=$!
bash file_monitor.sh &
file_pid=$!
trap 'kill "$auth_pid" "$file_pid" 2>/dev/null; wait' TERM INT
wait
