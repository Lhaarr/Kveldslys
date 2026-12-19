#!/bin/bash
set -eu
label=no.haarr.Kveldslys.login
domain="gui/$(id -u)"
file="$HOME/Library/LaunchAgents/$label.plist"
app="$HOME/Applications/Kveldslys.app"

case "${1:-}" in
install)
    test -x "$app/Contents/MacOS/Kveldslys"
    mkdir -p "$HOME/Library/LaunchAgents"
    tmp=$(mktemp "$file.XXXXXX")
    trap 'rm -f "$tmp"' EXIT
    plutil -create xml1 "$tmp"
    plutil -insert Label -string "$label" "$tmp"
    plutil -insert RunAtLoad -bool YES "$tmp"
    plutil -insert LimitLoadToSessionType -string Aqua "$tmp"
    plutil -insert ProgramArguments -json '["/usr/bin/open","-g"]' "$tmp"
    for arg in "$app" --args --login; do
        plutil -insert ProgramArguments -string "$arg" -append "$tmp"
    done
    plutil -lint "$tmp"
    mv "$tmp" "$file"
    launchctl bootout "$domain/$label" 2>/dev/null || true
    launchctl bootstrap "$domain" "$file"
    ;;
remove)
    launchctl bootout "$domain/$label" 2>/dev/null || true
    rm -f "$file"
    ;;
*) echo "Bruk: $0 install | remove" >&2; exit 1 ;;
esac
