#!/bin/sh
# rebuild and restart the login agent
set -e
cd "$(dirname "$0")"
swift build -c release
launchctl kickstart -k "gui/$(id -u)/inkbar"
