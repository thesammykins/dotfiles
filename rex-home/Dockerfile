# An always-on Rex server with its own Tailscale node. See compose.yaml.
FROM debian:trixie-slim

ENV LANG=C.UTF-8
ARG REX_CHANNEL=preview

RUN apt-get update && apt-get install -y --no-install-recommends \
      build-essential ca-certificates curl git gnupg iproute2 iptables jq less \
      openssh-server procps unzip vim-tiny xz-utils zsh && \
    curl -fsSL https://pkgs.tailscale.com/stable/debian/trixie.noarmor.gpg \
      -o /usr/share/keyrings/tailscale-archive-keyring.gpg && \
    curl -fsSL https://pkgs.tailscale.com/stable/debian/trixie.tailscale-keyring.list \
      -o /etc/apt/sources.list.d/tailscale.list && \
    apt-get update && apt-get install -y --no-install-recommends tailscale && \
    curl -fsSL https://pkgs.superlogical.com/rex/install.sh | sh -s -- --channel "$REX_CHANNEL" && \
    rm -rf /var/lib/apt/lists/*

# The server and every shell run as dev. Shells that ssh starts get the same
# runtime directory as the server, so rex finds its socket instead of
# starting a second server.
RUN useradd -m -u 1000 -s /bin/zsh dev && \
    echo 'XDG_RUNTIME_DIR=/run/user/1000' >> /etc/environment
COPY sshd.conf /etc/ssh/sshd_config.d/rex-home.conf
COPY entrypoint.sh /usr/local/bin/rex-home

ENTRYPOINT ["/usr/local/bin/rex-home"]
