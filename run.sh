#!/bin/sh
# usage: ./run.sh [-i | --install | -u | --uninstall]
set -e
cd "$(dirname "$0")"

agent="gui/$(id -u)/sumibar"
plist="$HOME/Library/LaunchAgents/sumibar.plist"

loaded() {
    launchctl print "$agent" >/dev/null 2>&1
}

unload() {
    if loaded; then
        launchctl bootout "$agent"
        # bootout can return before the agent is gone
        while loaded; do sleep 0.1; done
    fi
}

case "$*" in
    "")
        if loaded; then
            echo "sumibar is already running as a login agent, use --install to update or --uninstall first" >&2
            exit 1
        fi
        swift build -c release
        exec .build/release/sumibar
        ;;
    -i|--install)
        swift build -c release
        mkdir -p "$HOME/Library/LaunchAgents"
        cp sumibar.plist "$plist"
        plutil -replace ProgramArguments.0 -string "$PWD/.build/release/sumibar" "$plist"
        unload
        launchctl bootstrap "gui/$(id -u)" "$plist"
        ;;
    -u|--uninstall)
        unload
        rm -f "$plist"
        ;;
    *)
        echo "usage: $0 [-i | --install | -u | --uninstall]" >&2
        exit 1
        ;;
esac
