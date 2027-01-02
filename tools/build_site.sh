#!/usr/bin/env bash
# Builds playtca.ca (docs/website.md) into a folder: the page in site/,
# the pictures and fonts from branding/, the version, the download and the
# itch.io link stamped in, and version.json for the game's update check
# (UpdateCheck). GitHub Pages serves what it makes (.github/workflows/site.yml).
#
#   tools/build_site.sh [out=_site] [version=0.1.?] [itch=user/trans-canada-auto] [zip=URL] [patches="0.1.M ..."]
#
# zip is the Windows zip on the build's GitHub Release (build.yml, "Put it
# on a GitHub Release"); without one the download buttons go to itch.io,
# and version.json says nothing to update to. patches are the versions its
# Release has a patch from (TransCanadaAuto-patch-from-0.1.M.zip, beside the
# zip), so a game on one of those fetches only what changed.
#
# Open out/index.html in a browser to look at it before pushing.
set -euo pipefail
cd "$(dirname "$0")/.."

out="${1:-_site}"
version="${2:-0.1.?}"
itch="${3:-}"
zip="${4:-}"
patches="${5:-}"

# The itch.io page from ITCH_GAME ("user/game" is https://user.itch.io/game).
if [ -n "$itch" ]; then
	itch_url="https://${itch%%/*}.itch.io/${itch#*/}"
else
	itch_url="https://itch.io/search?q=trans-canada+auto"
fi

download="${zip:-$itch_url}"

rm -rf "$out"
mkdir -p "$out/img" "$out/fonts"
cp site/index.html site/site.css site/CNAME "$out/"
cp branding/logo_edition.png branding/icon.png "$out/img/"
cp branding/loading/0[1-6].jpg "$out/img/"
cp site/img/*.jpg "$out/img/" # the website's own screenshots (docs/website.md)
cp branding/fonts/BebasNeue-Regular.ttf branding/fonts/Anton-Regular.ttf \
	branding/fonts/LiberationSans-Bold.ttf branding/fonts/OFL-bebasneue.txt \
	branding/fonts/OFL-anton.txt branding/fonts/OFL-liberation.txt "$out/fonts/"

sed -i -e "s|{{VERSION}}|$version|g" -e "s|{{ITCH_URL}}|$itch_url|g" \
	-e "s|{{DOWNLOAD_URL}}|$download|g" "$out/index.html"
if [ -n "$zip" ]; then
	# The version the zip is (its Release's tag, v0.1.N), not the build's:
	# the game offers only what it can download.
	zip_version=$(echo "$zip" | sed -n 's|.*/download/v\([0-9.]*\)/.*|\1|p')
	base="${zip%/*}"
	list=""
	for p in $patches; do
		list="$list${list:+, }\"$p\": \"$base/TransCanadaAuto-patch-from-$p.zip\""
	done
	printf '{"version": "%s", "windows_zip": "%s", "patches": {%s}, "page": "https://playtca.ca/#install"}\n' \
		"${zip_version:-$version}" "$zip" "$list" > "$out/version.json"
fi
echo "playtca.ca built in $out ($version, $download)"
