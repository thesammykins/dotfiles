#!/bin/sh
# Start tailscaled and sshd, then run the Rex server as dev. When the server
# stops (rex server stop, or an update), the container exits and Docker
# starts it again with whatever rex is installed.
set -eu

mkdir -p /etc/ssh/keys /run/sshd /var/lib/tailscale
[ -f /etc/ssh/keys/ssh_host_ed25519_key ] ||
  ssh-keygen -q -t ed25519 -N '' -f /etc/ssh/keys/ssh_host_ed25519_key
install -d -o dev -g dev -m 700 /run/user/1000
chown dev:dev /home/dev
# An empty .zshrc keeps zsh's new-user wizard out of the first shell.
[ -e /home/dev/.zshrc ] || install -o dev -g dev -m 644 /dev/null /home/dev/.zshrc

# The node's login is kept in /var/lib/tailscale. The first time, sign in with
# docker exec -it rex-home tailscale up --hostname rex-home
tailscaled --state=/var/lib/tailscale/tailscaled.state >/var/log/tailscaled.log 2>&1 &
/usr/sbin/sshd -e

cd /home/dev
exec setpriv --reuid=dev --regid=dev --init-groups \
  env HOME=/home/dev USER=dev LOGNAME=dev SHELL=/bin/zsh XDG_RUNTIME_DIR=/run/user/1000 \
  rex server run
