#!/bin/bash
cd "$(dirname "$0")" || exit 1
BASE="$PWD"
mkdir -p data monitored reports
for n in 1 2 3 4 5; do [ -e "monitored/file$n.txt" ] || echo "SentryShell test file $n" > "monitored/file$n.txt"; done
touch data/auth.log data/incidents.log data/flagged_ips.txt
[ -f data/mode.txt ] || echo demo > data/mode.txt
start_one() {
    name="$1"; shift
    if [ -f "data/$name.pid" ] && kill -0 "$(cat "data/$name.pid")" 2>/dev/null; then
        echo "$name monitor already running."
        return
    fi
    nohup bash "$BASE/$name" "$@" > "$BASE/data/${name%.sh}_output.log" 2>&1 &
    echo $! > "data/$name.pid"
    echo "$name monitor started (PID $!)."
}
stop_all() {
    for name in auth_monitor.sh file_monitor.sh; do
        if [ -f "data/$name.pid" ]; then
            kill "$(cat "data/$name.pid")" 2>/dev/null || true
            rm -f "data/$name.pid"
        fi
    done
    echo 'Monitors stopped (if launched by this menu).'
}
report() {
    path="$BASE/reports/security_report.html"
    {
        echo '<!DOCTYPE html><html><head><meta charset="utf-8"><title>SentryShell Report</title><style>body{font:16px Arial;margin:40px;max-width:950px;background:#f6f8fc;color:#243047}pre{white-space:pre-wrap;background:white;padding:20px;border:1px solid #dae1e8;border-radius:8px}h1{color:#155e75}</style></head><body>'
        echo '<h1>SentryShell Security Report</h1>'
        echo "<p>Generated: $(date '+%Y-%m-%d %H:%M:%S %Z')</p>"
        echo "<p>Mode: $(cat data/mode.txt) | Incidents: $(wc -l < data/incidents.log)</p>"
        echo '<h2>Detected incidents</h2><pre>'
        sed -e 's/\&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' data/incidents.log
        echo '</pre><h2>Flagged IPs</h2><pre>'
        sed -e 's/\&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' data/flagged_ips.txt
        echo '</pre><p>Flagged does not always mean firewall-blocked.</p></body></html>'
    } > "$path"
    echo "Report created: $path"
}
while true; do
    echo
    echo '========== SentryShell =========='
    echo "Mode: $(cat data/mode.txt)"
    echo '1. Start monitoring'
    echo '2. Stop monitoring'
    echo '3. Check login attempts now'
    echo '4. Add demo failed logins'
    echo '5. Modify a demo file'
    echo '6. View incidents'
    echo '7. View flagged IPs'
    echo '8. Generate HTML report'
    echo '9. Switch demo/real mode'
    echo '10. Check monitor status'
    echo '11. Exit'
    read -r -p 'Enter choice: ' choice
    case "$choice" in
        1) start_one auth_monitor.sh; start_one file_monitor.sh ;;
        2) stop_all ;;
        3) bash auth_monitor.sh once ;;
        4) for n in 1 2 3 4; do echo "$(date '+%b %d %H:%M:%S') kali sshd[1234]: Failed password for invalid user test from 192.0.2.10 port 2222 ssh2" >> data/auth.log; done; echo 'Added 4 DEMO attempts.' ;;
        5) echo "Test at $(date)" >> monitored/file1.txt; echo 'Changed monitored/file1.txt.' ;;
        6) if [ -s data/incidents.log ]; then cat data/incidents.log; else echo 'No incidents yet.'; fi ;;
        7) if [ -s data/flagged_ips.txt ]; then cat data/flagged_ips.txt; else echo 'No flagged IPs yet.'; fi ;;
        8) report ;;
        9) stop_all; if [ "$(cat data/mode.txt)" = demo ]; then echo real > data/mode.txt; else echo demo > data/mode.txt; fi; echo "Switched to $(cat data/mode.txt) mode." ;;
        10) for name in auth_monitor.sh file_monitor.sh; do if [ -f "data/$name.pid" ] && kill -0 "$(cat "data/$name.pid")" 2>/dev/null; then echo "$name running"; else echo "$name stopped"; fi; done ;;
        11) echo 'Exit. Use option 2 first if you want monitoring stopped.'; exit ;;
        *) echo 'Choose 1 to 11.' ;;
    esac
done
