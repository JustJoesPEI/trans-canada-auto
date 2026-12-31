#!/usr/bin/env bash
# Builds playtca.ca (docs/website.md) into a folder: the page in site/,
# the pictures and fonts from branding/, the version and the itch.io link
# stamped in. GitHub Pages serves what it makes (.github/workflows/site.yml).
#
#   tools/build_site.sh [out=_site] [version=0.1.?] [itch=user/trans-canada-auto]
#
# Open out/index.html in a browser to look at it before pushing.
set -euo pipefail
cd "$(dirname "$0")/.."

out="${1:-_site}"
version="${2:-0.1.?}"
itch="${3:-}"

# The itch.io page from ITCH_GAME ("user/game" is https://user.itch.io/game).
if [ -n "$itch" ]; then
	itch_url="https://${itch%%/*}.itch.io/${itch#*/}"
else
	itch_url="https://itch.io/search?q=trans-canada+auto"
fi

rm -rf "$out"
mkdir -p "$out/img" "$out/fonts"
cp site/index.html site/site.css site/CNAME "$out/"
cp branding/logo_edition.png branding/icon.png "$out/img/"
cp branding/loading/0[1-6].jpg "$out/img/"
for shot in peakes queen-street victoria-park gas-station roundabout university; do
	cp "branding/screens/$shot.jpg" "$out/img/"
done
cp branding/fonts/BebasNeue-Regular.ttf branding/fonts/Anton-Regular.ttf \
	branding/fonts/LiberationSans-Bold.ttf branding/fonts/OFL-bebasneue.txt \
	branding/fonts/OFL-anton.txt branding/fonts/OFL-liberation.txt "$out/fonts/"

sed -i -e "s|{{VERSION}}|$version|g" -e "s|{{ITCH_URL}}|$itch_url|g" "$out/index.html"
echo "playtca.ca built in $out ($version, $itch_url)"
