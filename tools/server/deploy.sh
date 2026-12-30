#!/usr/bin/env bash
# Sends a server build to the server and restarts it (the "Deploy the
# server" step in .github/workflows/build.yml; docs/online.md):
#
#   tools/server/deploy.sh build/server 0.1.123
#
# Needs SERVER_HOST (the server's address) and an ssh-agent or ~/.ssh key
# for the user "tca" (tools/server/setup_vps.sh). Keeps the last five
# builds on the server, so one can be put back by hand.
set -euo pipefail
DIR="$1"
VERSION="$2"
HOST="tca@${SERVER_HOST:?SERVER_HOST is the server address}"
SSH="ssh -o StrictHostKeyChecking=accept-new"
$SSH "$HOST" "mkdir -p /opt/tca/releases/$VERSION"
scp -o StrictHostKeyChecking=accept-new -r "$DIR"/. "$HOST:/opt/tca/releases/$VERSION/"
$SSH "$HOST" "chmod +x /opt/tca/releases/$VERSION/TransCanadaAuto-server.x86_64 \
	&& ln -sfn /opt/tca/releases/$VERSION /opt/tca/current \
	&& sudo /usr/bin/systemctl restart tca-server \
	&& cd /opt/tca/releases && ls -1t | tail -n +6 | xargs -r rm -rf"
echo "Server on $VERSION"
