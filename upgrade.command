#!/usr/bin/env bash
# Double-click entry point for upgrade.sh.
# .command files open in Terminal.app; .sh files open in Xcode.

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$HERE"

bash "$HERE/upgrade.sh" "$@"
RC=$?

echo ""
if [ $RC -eq 0 ]; then
    echo "✓ upgrade.sh finished successfully."
else
    echo "✗ upgrade.sh exited with code $RC."
fi
echo "Press any key to close this window..."
read -n 1 -s
