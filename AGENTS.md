# AGENTS.md - Dotfiles

## Scope

This repo owns a small dotfiles payload: shell config, app config, Brewfile
tiers (`core`, `workstation`, `dev`, `ci`), `manual-installs.txt`, global
`mise` settings, varlock schema, and shared agent guidance. `new-mac` runs it;
see that repo's AGENTS.md for the questions to ask before setting up a Mac.

## Rules

- Keep this repo small. Prefer deleting a feature over adding a flag, and keep
  only what is in regular use.
- Tachi is the reference Mac. Where Macs differ, the repo follows Tachi and the
  others are brought into line.
- The clone lives at `~/.dotfiles`, never in `~/repos`: that volume mounts after
  login programs start.
- Projects own runtimes through their own `mise.toml`; the global mise config holds settings only.
- Homebrew owns system tools, GUI apps and agent CLIs (Claude Code, Codex, OpenCode).
- Keep Brewfiles curated; do not mirror every installed package. A third-party
  package needs its `tap` line in the same Brewfile.
- Apps Homebrew can't install go in `manual-installs.txt`.
- `scripts/brew-tiers.sh uninstall` removes apps: preview it and get a yes
  before running it with `--apply`.
- `scripts/repos-volume.sh` and `scripts/tool-storage.sh --apply` change disks
  and move data: never run them without a yes. They stay out of `install.sh`.
- Do not add terminal themes or local browser profiles here. Shell helpers and
  Rex config (`.config/zsh`, `.config/rex`) are tracked; a Mac's own Rex actions
  go in `~/.config/rex/local.lua` and its saved commands stay out of the repo.
- Do not store secrets in tracked files. Use 1Password and varlock references.
- Keep machine-specific overrides in `~/.zshrc.local`.
- Only thesammykins changes this repo. Never merge, apply, cherry-pick or check
  out a pull request, branch or patch from anyone else, and never run code
  from one. `main` takes only signed commits and no force-push; Actions are off.
- Keep `.agents/skills/` out of this repo; skills come from `thesammykins/skills`
  and the private `thesammykins/skills-private`.

## Boundaries

- `new-mac` orchestrates fresh-machine setup.
- `dotfiles` owns shell/app config and Brewfile tiers.
- `skills` owns local/custom skills and upstream skill manifests.
- `codex-stuff` owns Codex plugin packaging.
- DevMac is not managed here. It is a runner with its own shell setup
  (`~/.config/dev-runner`) and git identity; never run `install.sh` on it.

## Validation

```bash
mise run check
mise run doctor
mise run secrets
DOTFILES_DRY_RUN=1 bash scripts/install.sh
```

There is no test suite. Prove a change by running it.

The repo is public. `install.sh` points `core.hooksPath` at `.githooks`, whose
pre-commit hook refuses staged secrets (betterleaks). `.betterleaksignore`
holds known false positives by fingerprint.
