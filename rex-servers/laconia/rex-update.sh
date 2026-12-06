#!/bin/bash
# Daily, from rex-update.timer: upgrade the rex package from Rex's apt
# repository, then restart root's personal server onto it. A package upgrade
# never restarts a personal server, and a restart ends every program in its
# sessions, so it only restarts while the server holds no sessions. A busy
# server is retried on the next run. Output goes to the journal:
#   journalctl --user -u rex-update
set -u
export DEBIAN_FRONTEND=noninteractive

apt-get update -qq || echo "apt-get update failed; upgrading from the lists already here"
apt-get install -y -qq --only-upgrade -o Dpkg::Options::=--force-confold rex ||
    { echo "rex upgrade failed"; exit 1; }

installed=$(rex version | sed -n '1s/^rex //p')
if ! status=$(rex server status --autostart=false 2>&1); then
    echo "no server running; rex.socket starts $installed on the next connection"
    exit 0
fi
running=$(sed -n 's/^version: //p' <<<"$status")
if [[ "$running" == "$installed" ]]; then
    echo "server already runs $installed"
elif grep -q '^sessions: 0$' <<<"$status"; then
    echo "restarting server from $running to $installed"
    systemctl --user restart rex.service
else
    echo "server runs $running with open sessions; $installed waits for the next idle run"
fi
