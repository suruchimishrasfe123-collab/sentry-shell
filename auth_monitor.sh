#!/bin/bash
# Login log monitor. Run: bash auth_monitor.sh once [demo|real]
cd "$(dirname "$0")" || exit 1
mkdir -p data
mode="${2:-$(cat data/mode.txt 2>/dev/null)}"
[ "$mode" = real ] || mode=demo
log=data/auth.log
[ "$mode" = real ] && log=data/real_auth_snapshot.log
touch data/incidents.log data/flagged_ips.txt

check_logins() {
    if [ "$mode" = real ]; then
        # A small moving window of real SSH events; journal access may need sudo.
        if ! journalctl -u ssh -u sshd --since '2 minutes ago' -o cat --no-pager > "$log" 2>data/journal_error.log; then
            echo 'Cannot read SSH journal. See data/journal_error.log'
            return 1
        fi
        echo 'Source: real SSH journal (last 2 minutes)'
    else
        echo 'Source: sample data/auth.log (demo only)'
    fi
    grep -i 'Failed password' "$log" | awk '{for(i=1;i<=NF;i++) if($i=="from") print $(i+1)}' | sort | uniq -c |
    while read -r count ip; do
        [ -n "$ip" ] || continue
        if [ "$count" -ge 3 ] && [[ "$ip" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
            # Cooldown: don't repeatedly alert every three seconds for one IP.
            now=$(date +%s)
            old=$(awk -v ip="$ip" '$1==ip{print $2}' data/alert_state.txt 2>/dev/null | tail -1)
            [[ "$old" =~ ^[0-9]+$ ]] || old=0
            if (( now - old >= 120 )); then
                echo "$ip $now" >> data/alert_state.txt
                grep -Fxq "$ip" data/flagged_ips.txt || echo "$ip" >> data/flagged_ips.txt
                echo "$(date '+%Y-%m-%d %H:%M:%S') | LOGIN ALERT ($mode) | IP: $ip | Failed attempts: $count | Action: flagged" >> data/incidents.log
                echo "Alert: $count failed logins from $ip"
                if [ -f data/auto_block.enabled ]; then
                    bash firewall.sh auto "$ip" || echo 'Auto-block skipped (check firewall permissions).'
                fi
            fi
        fi
    done
}
if [ "$1" = once ]; then
    check_logins
else
    while true; do check_logins; sleep 3; done
fi
