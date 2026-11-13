#!/usr/bin/env bash
# Grundeinrichtung eines frischen Ubuntu-24.04-Servers für kolibri-inspect.de.
# Läuft als root auf dem Zielserver:
#
#   ssh root@<ip> 'bash -s' < scripts/server/einrichten.sh
#
# Idempotent: ein zweiter Lauf ändert nichts mehr.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

echo "== Pakete"
apt-get update -q
apt-get upgrade -yq
apt-get install -yq ca-certificates curl git ufw unattended-upgrades

echo "== Automatische Sicherheitsupdates"
dpkg-reconfigure -f noninteractive unattended-upgrades

echo "== Docker aus dem offiziellen Repository"
if ! command -v docker >/dev/null; then
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  . /etc/os-release
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $VERSION_CODENAME stable" \
    > /etc/apt/sources.list.d/docker.list
  apt-get update -q
  apt-get install -yq docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
fi
systemctl enable --now docker

echo "== SSH nur mit Schlüssel"
# Erst prüfen, dass ein Schlüssel hinterlegt ist, sonst sperrt man sich aus
[ -s /root/.ssh/authorized_keys ] || { echo "Kein authorized_keys — Abbruch" >&2; exit 1; }
cat > /etc/ssh/sshd_config.d/10-kolibri.conf <<'EOF'
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin prohibit-password
EOF
systemctl reload ssh

echo "== Firewall: nur SSH, HTTP, HTTPS"
# Docker veröffentlicht Ports an ufw vorbei. Deshalb veröffentlicht außer
# Traefik (network_mode: host) kein Container einen Port nach außen.
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp
ufw allow 80/tcp
ufw allow 443/tcp
ufw --force enable

echo "== Verzeichnisse"
mkdir -p /docker

echo "Fertig: $(docker --version), $(docker compose version)"
