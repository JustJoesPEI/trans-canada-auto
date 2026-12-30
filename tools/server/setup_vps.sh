#!/usr/bin/env bash
# One-time setup of a fresh Ubuntu server (an OVHcloud VPS) for the online
# server (docs/online.md, "Running a server"). Run it once, as root, on the
# server:
#
#   curl -sSL https://raw.githubusercontent.com/JustJoesPEI/trans-canada-auto/main/tools/server/setup_vps.sh | sudo bash -s -- "ssh-ed25519 AAAA... deploy"
#
# (Before it's on main, from the branch it's on, which it then fetches the
# service from too: .../trans-canada-auto/BRANCH/tools/server/setup_vps.sh
# | sudo TCA_REF=BRANCH bash -s -- "ssh-ed25519 ...".) Any Ubuntu 24.04
# server does, not only OVHcloud's.
#
# The argument is the public half of the key GitHub deploys with (the
# private half goes in the repository's secret SERVER_SSH_KEY). It:
#   - makes a user "tca" that runs the server and that GitHub copies new
#     builds in as (allowed to restart the server, nothing else);
#   - opens the firewall for SSH and the game (UDP 24680) only;
#   - installs the service (tca-server.service), which starts once the first
#     build arrives.
set -euo pipefail
KEY="${1:-}"
if [ -z "$KEY" ]; then
	echo "Give the deploy key's public half: setup_vps.sh \"ssh-ed25519 AAAA... deploy\"" >&2
	exit 1
fi
id tca >/dev/null 2>&1 || useradd --create-home --shell /bin/bash tca
install -d -o tca -g tca -m 755 /opt/tca /opt/tca/releases
install -d -o tca -g tca -m 700 /home/tca/.ssh
echo "$KEY" > /home/tca/.ssh/authorized_keys
chown tca:tca /home/tca/.ssh/authorized_keys
chmod 600 /home/tca/.ssh/authorized_keys
# tca may restart the server, and nothing else, as root.
echo 'tca ALL=(root) NOPASSWD: /usr/bin/systemctl restart tca-server, /usr/bin/systemctl status tca-server' > /etc/sudoers.d/tca
chmod 440 /etc/sudoers.d/tca
curl -fsSL "https://raw.githubusercontent.com/JustJoesPEI/trans-canada-auto/${TCA_REF:-main}/tools/server/tca-server.service" \
	-o /etc/systemd/system/tca-server.service
systemctl daemon-reload
systemctl enable tca-server
# The firewall: the game's port opened. Switched on (SSH and the game only)
# just on a machine where nothing else has opened a port of its own: on one
# shared with something else (a website), it's left as it was, or that'd be
# shut out.
if command -v ufw >/dev/null; then
	ufw allow OpenSSH
	ufw allow 24680/udp
	if ufw status | grep -q "Status: active"; then
		echo "Firewall on already: opened UDP 24680 in it."
	elif ss -Htln | awk '{print $4}' | grep -vqE '(:22|:53)$'; then
		echo "Firewall left off: something else here listens for connections. If the host has its own"
		echo "firewall (DigitalOcean's Cloud Firewalls), open UDP 24680 in it there."
	else
		ufw --force enable
	fi
fi
echo "Done. Push to main (or re-run the last build) and GitHub sends the server its first build."
