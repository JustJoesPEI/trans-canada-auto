#!/usr/bin/env bash
# Copies the online server's accounts and town (docs/persistent_town.md,
# "Backups") into one dated file in ~/backups on the server, as the user
# "tca":
#
#   backup.sh nightly   # from cron, every night; the last 14 kept
#   backup.sh deploy    # from deploy.sh, before a new build starts; the last 10 kept
#   backup.sh           # by hand; the last 10 kept
#
# Each is a .tar.gz of accounts/, town/ and bans.txt (those there are),
# named by the time and why, e.g. 2027-01-03-0417-nightly.tar.gz. The
# server writes each file whole (a .tmp swapped in), so a copy taken while
# it runs has every file as it was written last, never half of one.
# Putting one back is in docs/online.md, "Backups".
#
# TCA_DATA and TCA_BACKUPS change where from and where to (for trying it).
set -euo pipefail
WHY="${1:-hand}"
case "$WHY" in
	nightly) KEEP=14 ;;
	deploy|hand) KEEP=10 ;;
	*) echo "backup.sh [nightly|deploy|hand]" >&2; exit 1 ;;
esac
DATA="${TCA_DATA:-$HOME/.local/share/godot/app_userdata/Trans-Canada Auto}"
OUT="${TCA_BACKUPS:-$HOME/backups}"
mkdir -p "$OUT"
chmod 700 "$OUT"
PARTS=()
for p in accounts town bans.txt; do
	[ -e "$DATA/$p" ] && PARTS+=("$p")
done
if [ ${#PARTS[@]} -eq 0 ]; then
	echo "Nothing to back up yet in $DATA"
	exit 0
fi
NAME="$(date -u +%Y-%m-%d-%H%M%S)-$WHY.tar.gz"
# (Written beside, then swapped in: a backup cut off halfway never looks whole.)
tar -czf "$OUT/.$NAME.part" -C "$DATA" --exclude='*.tmp' "${PARTS[@]}"
mv "$OUT/.$NAME.part" "$OUT/$NAME"
# Only the last $KEEP of this kind; the other kinds keep their own.
ls -1t "$OUT" | grep -- "-$WHY\.tar\.gz$" | tail -n +$((KEEP + 1)) | sed "s|^|$OUT/|" | xargs -r rm -f
echo "Backed up ${PARTS[*]} to $OUT/$NAME ($(du -h "$OUT/$NAME" | cut -f1))"
