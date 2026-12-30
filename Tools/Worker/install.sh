#!/bin/bash
set -euo pipefail
umask 077
cd "$(dirname "$0")"
root="$HOME/.tact-worker"
label=com.user01816362.Tact.worker
domain="gui/$(id -u)"
plist="$HOME/Library/LaunchAgents/$label.plist"
if [[ "${1:-}" == stop ]]; then
  launchctl bootout "$domain/$label"
  rm -f "$plist"
  exit 0
fi
[[ "$(uname -s)" == Darwin && -x ./tact-worker && ! -L "$root" ]]
mkdir -p "$root" "$HOME/Library/LaunchAgents"
chmod 700 "$root"
if [[ ! -f "$root/config.json" ]]; then
  printf '%s\n' '{"endpoint":"","model":"","token":"","pages":[]}' > "$root/config.json"
  printf 'Configure %s/config.json and run this installer again.\n' "$root"
  exit 1
fi
[[ ! -L "$root/config.json" ]]
chmod 600 "$root/config.json"
./tact-worker validate
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
plutil -create xml1 "$tmp/job.plist"
plutil -insert Label -string "$label" "$tmp/job.plist"
plutil -insert ProgramArguments -array "$tmp/job.plist"
plutil -insert ProgramArguments.0 -string "$root/tact-worker" "$tmp/job.plist"
plutil -insert ProgramArguments.1 -string tick "$tmp/job.plist"
plutil -insert RunAtLoad -bool YES "$tmp/job.plist"
plutil -insert StartInterval -integer 60 "$tmp/job.plist"
plutil -lint "$tmp/job.plist"
if launchctl print "$domain/$label" >/dev/null 2>&1; then
  launchctl bootout "$domain/$label"
fi
install -m 700 ./tact-worker "$root/tact-worker"
install -m 600 "$tmp/job.plist" "$plist"
launchctl bootstrap "$domain" "$plist"
