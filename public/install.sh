#!/bin/sh
# PiHome for Raspberry Pi OS Desktop. Keep stdin available for curl | sh.
set -eu

fail() { printf 'PiHome: %s\n' "$*" >&2; exit 1; }

choose() {
    exec 3<>/dev/tty
    saved=$(stty -g <&3)
    trap 'stty "$saved" <&3' EXIT
    trap 'exit 1' INT TERM HUP
    stty -echo -icanon min 1 time 0 <&3
    boot=x
    printf '\nPiHome   /   Raspberry Pi OS Desktop\n\nInstall the latest GitHub release in ~/.local/bin.\nInstall missing runtime packages with sudo apt-get.\nDesktop auto-login is needed for unattended startup.\n\nSpace toggles   Enter installs   Q cancels\n' >&3
    while :; do
        printf '\r[%s] Start on boot at desktop login (systemd) ' "$boot" >&3
        key=$(dd bs=1 count=1 2>/dev/null <&3)
        case "$key" in
            ' ') if [ "$boot" = x ]; then boot=' '; else boot=x; fi ;;
            '') break ;;
            q|Q) printf '\nCancelled.\n' >&3; exit 0 ;;
        esac
    done
    stty "$saved" <&3
    trap - EXIT INT TERM HUP
    printf '\n\n' >&3
    exec 3>&-
}

install_pihome() {
    [ "$(id -u)" != 0 ] || fail 'Run as your desktop user without sudo.'
    command -v python3 >/dev/null || fail "Install python3 first."
    [ "$(dpkg --print-architecture)" = arm64 ] || fail 'Requires 64-bit Raspberry Pi OS Desktop.'
    . /etc/os-release
    [ "${VERSION_ID:-0}" -ge 12 ] || fail 'Requires Bookworm or newer.'
    choose
    config=${XDG_CONFIG_HOME:-"$HOME/.config"}
    unit=$config/systemd/user/pihome.service
    desktop=$config/autostart/pihome.desktop
    if [ -e "$unit" ] && ! grep -Fxq 'ExecStart=%h/.local/bin/pihome --fullscreen' "$unit"; then
        fail "An existing custom service is present at $unit."
    fi
    if [ -e "$desktop" ] && ! grep -q 'start pihome.service' "$desktop"; then
        fail "An existing custom startup entry is present at $desktop."
    fi
    if [ "$boot" = x ] || [ -e "$unit" ]; then
        systemctl --user show-environment >/dev/null || fail 'Run from your Pi desktop session.'
    fi

    bin=$HOME/.local/bin
    mkdir -p "$bin"
    temp=$(mktemp -d "$bin/.pihome-install.XXXXXXXX")
    trap 'rm -rf "$temp"' EXIT
    repo=devalexwhite/pihome
    asset=pihome-linux-aarch64
    curl -fsSL --retry 2 "https://api.github.com/repos/$repo/releases/latest" -o "$temp/release"
    python3 - "$temp/release" "$asset" >"$temp/metadata" <<'PY'
import json, re, sys
with open(sys.argv[1]) as f:
    release = json.load(f)
tag = release["tag_name"]
digest = next((a["digest"] for a in release["assets"] if a["name"] == sys.argv[2]), "")
if not re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+", tag) or not re.fullmatch(r"sha256:[0-9a-f]{64}", digest or ""):
    sys.exit("Missing stable PiHome release or SHA-256 digest.")
print(tag, digest[7:])
PY
    read -r tag digest <"$temp/metadata"
    printf 'Downloading PiHome %s\n' "$tag"
    curl -fSL --retry 2 "https://github.com/$repo/releases/download/$tag/$asset" -o "$temp/pihome"
    printf '%s  %s\n' "$digest" "$temp/pihome" | sha256sum -c -
    ssl=libssl3
    if [ "$VERSION_ID" -ge 13 ]; then ssl=libssl3t64; fi
    sudo apt-get install -y libsdl2-2.0-0 libcairo2 libfreetype6 "$ssl" dnsmasq-base </dev/tty
    chmod 755 "$temp/pihome"
    [ "v$("$temp/pihome" --version)" = "$tag" ] || fail 'Version check failed.'
    mv -f "$temp/pihome" "$bin/pihome"

    if [ "$boot" = x ]; then
        mkdir -p "$(dirname "$unit")" "$(dirname "$desktop")"
        cat >"$unit" <<'UNIT'
[Unit]
Description=PiHome dashboard
PartOf=graphical-session.target

[Service]
ExecStart=%h/.local/bin/pihome --fullscreen
Restart=on-failure
RestartSec=5
UNIT
        # Start only once the compositor has supplied the display environment.
        cat >"$desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=PiHome
Exec=sh -c "systemctl --user import-environment DISPLAY WAYLAND_DISPLAY XAUTHORITY XDG_SESSION_TYPE && systemctl --user start pihome.service"
DESKTOP
        systemctl --user daemon-reload
        if [ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]; then
            systemctl --user import-environment DISPLAY WAYLAND_DISPLAY XAUTHORITY XDG_SESSION_TYPE
            systemctl --user restart pihome.service
        fi
        echo 'PiHome will start at desktop login.'
    else
        if [ -f "$desktop" ] && grep -q 'start pihome.service' "$desktop"; then
            rm "$desktop"
            systemctl --user stop pihome.service
        fi
        echo 'Start manually with ~/.local/bin/pihome --fullscreen'
    fi
}
install_pihome
