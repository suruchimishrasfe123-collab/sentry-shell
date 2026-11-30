#!/bin/bash
# Optional: run this from a LOCAL Kali folder, not /media/sf_Kali_Share.
cd "$(dirname "$0")" || exit 1
BASE="$PWD"
[ "$EUID" -eq 0 ] || { echo 'Run: sudo bash install_service.sh'; exit 1; }
cat > /etc/systemd/system/sentryshell.service <<EOF
[Unit]
Description=SentryShell security monitoring
After=network.target

[Service]
Type=simple
WorkingDirectory=$BASE
ExecStart=/bin/bash $BASE/run_service.sh
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
echo 'Service installed but NOT enabled or started.'
echo 'To start: sudo systemctl start sentryshell'
echo 'To enable on boot: sudo systemctl enable sentryshell'
echo 'To check: sudo systemctl status sentryshell'
echo 'To stop: sudo systemctl stop sentryshell'
