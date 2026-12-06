#!/bin/bash
# Runs root's Rex server on Ganymede, which is Unraid: no systemd and no
# package manager, and the root filesystem is rebuilt at every boot. The go
# file starts this script at boot. It:
#   - installs Rex at start and once a day with Rex's install.sh --tarball,
#     which checks the download against its published sha256, and keeps a copy
#     on the flash drive so the next boot has a rex before the network is up;
#   - starts the server with FLAGS whenever none is running (stop, crash, or a
#     boot before tailscaled was ready);
#   - restarts a server that runs an older version than the one installed, or
#     that a plain `rex` command autostarted without FLAGS, but only while it
#     holds no sessions, so a restart never ends anyone's programs.
# Logs to syslog under the tag rex-supervisor.
export HOME=/root XDG_RUNTIME_DIR=/run/user/0
REX=/usr/local/bin/rex
CACHE=/boot/config/rex/rex
CHANNEL=preview
FLAGS=(--log-max-size 50MiB --extra-listen tailnet://:7297 --tailnet-allow-identified)
UPDATE_EVERY=86400
log() { logger -t rex-supervisor "$*"; }

# Everything this script starts closes fd 9 (9>&-), so a server never inherits
# the lock and keeps holding it after this script exits.
exec 9>/run/rex-supervisor.lock
flock -n 9 || { echo "rex-supervisor already running"; exit 0; }
install -d -m 700 "$XDG_RUNTIME_DIR"

update_rex() {
    local dir out
    dir=$(mktemp -d) || return
    if out=$(curl -fsSL https://pkgs.superlogical.com/rex/install.sh -o "$dir/install.sh" &&
        sh "$dir/install.sh" --tarball --channel "$CHANNEL" 2>&1 9>&-); then
        cp "$REX" "$CACHE.new" && mv "$CACHE.new" "$CACHE"
        log "$(tail -n 1 <<<"$out" | head -c 300); installed $("$REX" version | head -n 1)"
    else
        log "update failed, keeping $("$REX" version 2>/dev/null | head -n 1): $(tail -n 3 <<<"$out" | tr '\n' ' ' | head -c 300)"
    fi
    rm -rf "$dir"
}

log "started"
last_update=0
warned=""
while true; do
    if (($(date +%s) - last_update >= UPDATE_EVERY)); then
        update_rex
        last_update=$(date +%s)
    fi
    installed=$("$REX" version 2>/dev/null | sed -n '1s/^rex //p')
    if status=$("$REX" server status --autostart=false 2>&1); then
        running=$(sed -n 's/^version: //p' <<<"$status")
        problem=""
        grep -q 'tailnet://:7297' <<<"$status" || problem="lacks the tailnet listener"
        [[ "$running" == "$installed" ]] || problem="runs $running, not the installed $installed"
        if [[ -z "$problem" ]]; then
            warned=""
        elif grep -q '^sessions: 0$' <<<"$status"; then
            log "server $problem and is empty; restarting it"
            "$REX" server stop --autostart=false >/dev/null 2>&1 9>&-
            continue
        elif [[ "$warned" != "$problem" ]]; then
            log "server $problem but has sessions; restarting it once they close"
            warned=$problem
        fi
    elif out=$("$REX" server start --autostart=false "${FLAGS[@]}" 2>&1 9>&-); then
        log "$out"
    else
        log "start failed, retrying: $out"
    fi
    sleep 15
done
