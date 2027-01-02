# Dotfiles

Shell and app config, Brewfile tiers and shared agent instructions for Sammy's
Macs. The checkout lives at `~/.dotfiles`,
on the startup disk: `~/repos` mounts after login programs such as Rex start;
[`new-mac`](https://github.com/thesammykins/new-mac) installs and updates it:

```bash
git clone https://github.com/thesammykins/new-mac.git /tmp/new-mac && /tmp/new-mac/setup.sh
```

`scripts/install.sh` links every path in `scripts/managed-paths.txt` into
`$HOME`, copying anything it replaces to `~/.dotfiles.backup/<timestamp>`.
Commit signing is linked only on Macs with the 1Password app; the SSH agent
offers two items from the "Keys" vault (`.config/1Password/ssh/agent.toml`):
"SSH Key" for every login, GitHub included, and "GitHub Signing" for commit
signing only. Rerun it once 1Password and Aside have
each been opened, and it connects 1Password to Aside.
Machine-only settings go in `~/.zshrc.local` and `~/.gitconfig`, which the
script creates empty. Skills, secrets and terminal-app themes live elsewhere.
macOS defaults (dark mode, Dock, Finder, trackpad, clock) are written only with
`DOTFILES_APPLY_MACOS_DEFAULTS=1`; log out afterwards. Type `keys` in a shell for a shortcut reference.

## Rex

`.config/rex` is the [Rex](https://www.superlogical.com/rex) terminal setup:
files in `fresh` beside the pane (Cmd-B), a `yazi` file picker (Cmd-Shift-B),
saved commands (Ctrl-Shift-R), prompt jumps and done/failed status for long
commands. Rex has no Homebrew cask, so `scripts/install-rex.sh` installs the
newest build from Rex's update feed when the app is missing; `new-mac` runs it
for desktop profiles. After changing `init.lua`, run
`rex config check && rex config reload`. A Mac's own actions go in
`~/.config/rex/local.lua`; saved commands are copied from
`workflows/commands.txt` on first use and then belong to that Mac.

It also opens an agent beside the pane (Cmd-Shift-A: Claude Code, Codex,
OpenCode or any typed command), previews Markdown with `mddog`
(Cmd-Shift-M), and opens a folder as its own session (Opt-Cmd-N; a repo's layout is `REPO` in
`init.lua`, which `cd` into a repo uses too). Ctrl-X Ctrl-O copies the last
command's output and `explain` gives a one-off answer about it.

Remote hosts are not tracked here. Each Mac follows one Rex server, its home,
for hosts and shortcuts: add hosts once on the home Mac, and point other
devices at it with `rex home set <its Rex address>`.

`rex-servers/` holds the Rex server setup of the Linux hosts: Laconia's
systemd drop-in and daily update timer, and Ganymede's supervisor, which
installs, updates and runs Rex there because Unraid has no systemd. Both
listen on the machine's own Tailscale at port 7297 and only restart a server
that has no sessions. `rex-servers/manage apply HOST` copies a host's files,
and `rex-servers/manage verify [HOST]` checks one host or all of them.

Every host on the tailnet (`100.*`, `*.ts.net`) logs in with the "SSH Key"
item and nothing else: `.ssh/tailnet.conf`, which `install.sh` includes at the
top of `~/.ssh/config`. A new host needs that item's public key
(`.ssh/ssh-key.pub`) in its `authorized_keys` and no config here. Password
login is off for these hosts, so a Rex login before 1Password is running fails
at once and retries instead of hanging on a password prompt.
A Mac can add its Secure Enclave key as a fallback for when 1Password is locked,
in its own `~/.ssh/config`; see `docs/device-authentication.md`.
When a Mac's own 1Password is down, its ssh (`tailnet.conf`) and commit signing
(`git-ssh-sign`) use an agent another Mac forwards to `~/.fleet-agent/*.sock`,
if there is one. Macs set up before the `fleet` command was retired still
forward from `local.fleet-agent.*` launchd jobs; nothing here creates new ones.

`ask QUESTION` opens Claude Code, Codex or OpenCode in this terminal with the
question, recent commands and the last output. A line starting with `# ` becomes
a suggested command. See `.config/zsh/ask.zsh` for the settings.

## Brewfile tiers

| Tier | File | For |
| --- | --- | --- |
| `core` | `Brewfile` | Every Mac except CI runners |
| `workstation` | `Brewfile.workstation` | Personal apps |
| `dev` | `Brewfile.dev` | Developer tools and agent CLIs |
| `ci` | `Brewfile.ci` | CI runner Macs, on their own |

```bash
scripts/brew-tiers.sh install core workstation dev
scripts/brew-tiers.sh uninstall dev           # preview
scripts/brew-tiers.sh uninstall --apply dev   # do it
```

Uninstall keeps anything a kept tier still lists, and keeps Tailscale unless
you pass `--remove-tailscale`. Apps Homebrew can't install are listed in
`manual-installs.txt`.

## Repos volume

new-mac runs `repos-volume.sh` on personal and work Macs; `tool-storage.sh` is
always run by hand. Adapted from
[elithrar/dotfiles](https://github.com/elithrar/dotfiles/tree/main#macos-repos-volume)
(MIT). Read upstream's README for the full recovery notes.

```bash
bash scripts/repos-volume.sh          # once; asks for sudo
bash scripts/tool-storage.sh          # preview
bash scripts/tool-storage.sh --apply  # move caches, leave symlinks
```

`repos-volume.sh` adds an APFS volume to the startup container, without setting
up encryption for it (`diskutil info ~/repos | grep FileVault` shows its state),
mounted at `~/repos` via a UUID entry in `/etc/fstab`, with Spotlight and
persistent FSEvents off. It shares free space with the startup disk; it is not
extra capacity. It refuses a non-empty `~/repos`, never deletes or force-unmounts
anything, and keeps its state in `/var/db/dotfiles-repos-$(id -u)/record`. If it
stops part-way, inspect that record and `diskutil apfs list` before rerunning;
never delete the volume or record just to retry.

`tool-storage.sh` moves mise, Rust, npm/pnpm, uv/pip, Go, Bun, Gradle, SwiftPM
and Xcode DerivedData onto `~/repos/.tools`. Quit Xcode and Android Studio and run
`gradle --stop` first, and run it from Terminal, not from a mise-installed tool.
Rerun after installing a new toolchain.

new-mac creates this volume before cloning anything into `~/repos` (personal and
work profiles), which is why the bootstrap clone above goes to
`/tmp`. CI and minimal profiles use a plain `~/repos` folder. To move a project
in by hand, `ditto` it into `~/repos`, verify it, run `mise trust` in it (mise
trusts configs by real path).

## Signing command

`signctl` launches the reviewed native binary installed at
`~/.local/libexec/signctl/signctl`, preserving the current directory. The launcher
does not fetch or execute project source. `signctl --help` explains the commands;
`signctl capabilities` reports machine-readable support and limitations.
The current binary is an Apple signing prototype. Other platform adapters and
the approval service are not ready, and live CI signing remains disabled.

## Checks

```bash
mise run check                 # lint the scripts and shell config
mise run doctor                # is this Mac's setup in effect?
mise run doctor links rex      # only some of: links, rex, hosts, jobs
```

`mise.toml` pins the tools the checks need; mise installs them on first run.
Homebrew installs no language runtimes or project tools: each project pins its
own in its `mise.toml`.

## Orbs

`.agents/setup` installs missing Linux validation tools and mise for Amp's cached
orb snapshot. Warm runs reuse installed tools. It does not link dotfiles, install
Homebrew tiers, or change disks. No resume hook or services are needed.
`mise run check` works there; `install.sh` and `doctor` are macOS only.

## Device authentication

See [device authentication](docs/device-authentication.md) for per-host
1Password key selection, a Secure Enclave SSH trial, recovery access and
Touch ID for sudo. Preview the native sudo setup with
`bash scripts/touchid-sudo.sh`; applying it is a separate local step.
