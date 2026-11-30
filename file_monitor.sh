#!/bin/bash
# Detect file changes using checksums. Reads system files; never edits them.
cd "$(dirname "$0")" || exit 1
mkdir -p data monitored
files=(monitored/file1.txt monitored/file2.txt monitored/file3.txt monitored/file4.txt monitored/file5.txt)
# Only read these five real system configuration files; they may change normally.
if [ "$(cat data/mode.txt 2>/dev/null)" = real ]; then
    files+=(/etc/passwd /etc/group /etc/hosts /etc/hostname /etc/resolv.conf)
fi
snapshot() {
    for file in "${files[@]}"; do
        [ -r "$file" ] && sha256sum "$file" || echo "UNREADABLE $file"
    done
}
previous=$(snapshot)
echo "Watching ${#files[@]} files (checks every 3 seconds)."
while true; do
    sleep 3
    current=$(snapshot)
    if [ "$current" != "$previous" ]; then
        # Compare current hashes against previous, one filename at a time.
        while IFS= read -r entry; do
            name="${entry#*  }"
            [ "$name" = "$entry" ] && continue
            old=$(printf '%s\n' "$previous" | grep -F -- "  $name" | head -1)
            if [ "$entry" != "$old" ]; then
                echo "$(date '+%Y-%m-%d %H:%M:%S') | FILE ALERT | $name | Action: change recorded" >> data/incidents.log
                echo "File changed: $name"
            fi
        done <<< "$current"
        previous="$current"
    fi
done
