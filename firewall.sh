#!/bin/bash
# Optional real firewall block using a separate nftables table and 60s timeout.
# Default project never blocks anyone. Requires sudo; don't block your own IP.
cd "$(dirname "$0")" || exit 1
[ "$EUID" -eq 0 ] || { echo 'Firewall needs sudo/root. No changes made.'; exit 1; }
command -v nft >/dev/null || { echo 'Install nftables first: sudo apt install nftables'; exit 1; }
action="$1"; ip="$2"
if [ "$action" = list ]; then
    nft list table inet sentryshell 2>/dev/null || echo 'No SentryShell firewall table.'
    exit 0
fi
if [ "$action" = clear ]; then
    nft delete table inet sentryshell 2>/dev/null || true
    echo 'Removed SentryShell firewall table.'
    exit 0
fi
[ "$action" = auto ] || { echo 'Usage: sudo bash firewall.sh list|clear'; exit 1; }
# Validate IPv4 and avoid local/non-public addressing to reduce accidental lockouts.
[[ "$ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || exit 1
IFS=. read -r a b c d <<< "$ip"
for n in "$a" "$b" "$c" "$d"; do (( 10#$n <= 255 )) || exit 1; done
# Skip private, loopback, link-local, documentation and other special ranges.
if (( a == 0 || a == 10 || a == 127 || a >= 224 || (a == 169 && b == 254) || (a == 172 && b >= 16 && b <= 31) || (a == 192 && b == 168) || (a == 192 && b == 0 && c == 2) || (a == 198 && b == 51 && c == 100) || (a == 203 && b == 0 && c == 113) )); then
    echo "Skipped protected/special IP: $ip"
    exit 1
fi
nft list table inet sentryshell >/dev/null 2>&1 || nft add table inet sentryshell || exit 1
nft list set inet sentryshell blocked_ipv4 >/dev/null 2>&1 || nft add set inet sentryshell blocked_ipv4 '{ type ipv4_addr; flags timeout; }' || exit 1
nft list chain inet sentryshell input >/dev/null 2>&1 || nft add chain inet sentryshell input '{ type filter hook input priority 0; policy accept; }' || exit 1
nft -a list chain inet sentryshell input | grep -q '@blocked_ipv4' || nft add rule inet sentryshell input ip saddr @blocked_ipv4 drop || exit 1
nft add element inet sentryshell blocked_ipv4 "{ $ip timeout 60s }" || exit 1
echo "$(date '+%Y-%m-%d %H:%M:%S') | FIREWALL | IP: $ip | Action: 60-second nftables block" >> data/incidents.log
echo "Blocked $ip for 60 seconds."
