#!/usr/bin/env bash
# shellcheck disable=SC2329  # check_NAME is called by name.
# Checks that this Mac's setup is really in effect. Read-only. Each check runs
# on its own, so one can be repeated after a fix:
#   scripts/doctor.sh [links] [rex] [hosts] [jobs]     all when none are named
# Exits 1 if any check fails; a warning does not.
set -uo pipefail

DOTFILES="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
failed=0
ok() { echo "  ok    $1"; }
warn() { echo "  warn  $1"; }
fail() { echo "  FAIL  $1"; failed=1; }

check_links() {
    local relative link bad=0 mount
    # A clone on another volume (~/repos) is missing when login programs such
    # as Rex start, and they run without their config until it mounts.
    mount="$(df -P "$DOTFILES" | awk 'NR == 2 { print $NF }')"
    case "$mount" in
        / | /System/Volumes/Data) ok "clone is on the startup disk" ;;
        *) fail "clone is on $mount, which mounts after login programs start; move it to ~/.dotfiles and run install.sh" ;;
    esac
    while IFS= read -r relative; do
        [[ -n "$relative" ]] || continue
        # install.sh leaves signing out on Macs without 1Password.
        [[ "$relative" == .config/git/signing.gitconfig && ! -d /Applications/1Password.app ]] && continue
        if [[ "$(readlink "$HOME/$relative")" != "$DOTFILES/$relative" || ! -e "$HOME/$relative" ]]; then
            fail "$HOME/$relative is not linked to this clone; run scripts/install.sh"; bad=1
        fi
    done < "$DOTFILES/scripts/managed-paths.txt"
    [[ $bad == 1 ]] || ok "every managed path is linked"
    bad=0
    while IFS= read -r link; do
        fail "dead link: $link -> $(readlink "$link")"; bad=1
    done < <(find "$HOME" "$HOME/.config" "$HOME/.local/bin" "$HOME/.claude" -maxdepth 1 -type l ! -exec test -e {} \; -print 2>/dev/null)
    [[ $bad == 1 ]] || ok "no dead links in ~, ~/.config, ~/.local/bin or ~/.claude"
    # Commands left behind by removed apps, in the PATH a login shell gets.
    bad=0
    while IFS= read -r link; do
        warn "dead command: $link -> $(readlink "$link")"; bad=1
    done < <(zsh -lic 'print -rl -- $path' 2>/dev/null | grep -E "^($HOME|/usr/local|/opt/homebrew)/" | grep -vxF "$HOME/.local/bin" | sort -u |
        while IFS= read -r dir; do [[ ! -d "$dir" ]] || find "$dir/" -maxdepth 1 -type l ! -exec test -e {} \; -print 2>/dev/null; done)
    [[ $bad == 1 ]] || ok "no dead commands on PATH"
}

check_rex() {
    local cli="$HOME/.local/bin/rex" out running
    [[ -d /Applications/Rex.app ]] || { warn "Rex is not installed"; return; }
    [[ -x "$cli" ]] || { fail "$cli does not run; run scripts/install-rex.sh"; return; }
    if out="$("$cli" config check 2>&1)"; then ok "init.lua is valid"
    else fail "init.lua has errors: $(grep -i '^error' <<<"$out" | head -n 3)"; fi
    # The server keeps what it read when it started, so ask it, not the file.
    if out="$("$cli" keymap --autostart=false 2>&1)" && [[ "$out" == *init.lua:* ]]; then
        ok "the running server has loaded init.lua"
    else
        fail "the running server has not loaded init.lua: $(grep -i '^error' <<<"$out" | head -n 1); run: rex config reload"
    fi
    if out="$("$cli" terminfo status 2>&1)" && ! grep -q 'out of date' <<<"$out"; then ok "terminfo guard is current"
    else warn "terminfo guard is out of date; run: rex terminfo setup"; fi
    running="$("$cli" whoami --json 2>/dev/null | jq -r .rex_version)"
    echo "  info  server $running, app $(defaults read /Applications/Rex.app/Contents/Info RexVersion)"
}

check_hosts() {
    local label version
    command -v rex >/dev/null 2>&1 || { warn "Rex is not installed"; return; }
    while IFS= read -r label <&3; do
        version="$(rex -S "$label" --timeout 5s whoami --json 2>/dev/null | jq -r .rex_version)"
        if [[ -n "$version" ]]; then ok "$label runs $version"; else warn "$label is not answering"; fi
    done 3< <(rex hosts list --json | jq -r '.hosts[].host.label')
}

# This user's own launchd jobs (local.*): failing, or two doing the same thing.
check_jobs() {
    local pid status label plist args seen="" bad=0
    while read -r pid status label; do
        [[ "$label" == local.* && "$pid" == - && "$status" != 0 ]] || continue
        warn "$label last exited $status"; bad=1
    done < <(launchctl list)
    for plist in "$HOME"/Library/LaunchAgents/local.*.plist; do
        [[ -e "$plist" ]] || continue
        args="$(plutil -extract ProgramArguments json -o - "$plist" 2>/dev/null | shasum | cut -d' ' -f1)"
        case "$seen" in
            *"$args"*) warn "$(basename "$plist" .plist) repeats another job"; bad=1 ;;
        esac
        seen="$seen $args"
    done
    [[ $bad == 1 ]] || ok "local launchd jobs are healthy"
}

[[ $# -gt 0 ]] || set -- links rex hosts jobs
for name in "$@"; do
    case "$name" in
        links | rex | hosts | jobs) echo "$name"; "check_$name" ;;
        *) echo "unknown check: $name (links, rex, hosts, jobs)" >&2; exit 2 ;;
    esac
done
exit "$failed"
