#!/bin/bash
# The style tour: the same pictures every pass, so every pass is judged the
# same way and nothing drifts (docs/style.md, "How a style pass works").
#
#   tools/style_tour.sh                 town spots and the studios
#   tools/style_tour.sh --town          just the town spots
#   tools/style_tour.sh --studios       just the props, uniforms and cars
#   tools/style_tour.sh --low           the town on the Low setting too
#   tools/style_tour.sh --flicker       how much the town spots crawl on Low
#                                       at 60% (tools/flicker.py), against
#                                       the approved scores; fails if any
#                                       spot crawls a tenth more
#   tools/style_tour.sh --flicker-approve   make the scores just taken the
#                                       approved ones
#   tools/style_tour.sh --approve       Joe liked all of it: make these the
#                                       new approved pictures (docs/style_refs/)
#   tools/style_tour.sh --approve=s_car_civique,s_car_bucko
#                                       Joe approved only these (name prefixes):
#                                       approve only what he names
#
# The cars: the Civique and the Bucko are the reference cars (docs/style.md),
# shown beside the rest so they're brought to the same level.
#
# Writes /tmp/tca-style/now/*.png, then two sheets:
#   /tmp/tca-style/tour.jpg      everything, labelled
#   /tmp/tca-style/compare.jpg   approved (left) against now (right)
# Show Joe compare.jpg. When he approves, run with --approve (it only
# copies the pictures already taken; it doesn't take new ones).
#
# The town spots go through tools/shot.sh (a running game, a few minutes
# for the first, seconds after); the studios through their own scripts.
# In a cloud container everything draws in software: allow 20-40 minutes.

set -u
cd "$(dirname "$0")/.."
OUT=/tmp/tca-style
NOW="$OUT/now"
REFS=docs/style_refs/approved
TOWN=1
STUDIOS=1
LOW=""
FLICKER=""
FLICKER_APPROVE=""
APPROVE=""
ONLY=""
for a in "$@"; do
	case "$a" in
		--town) STUDIOS="" ;;
		--studios) TOWN="" ;;
		--low) LOW=1 ;;
		--flicker) FLICKER=1 ;;
		--flicker-approve) FLICKER_APPROVE=1 ;;
		--approve) APPROVE=1 ;;
		--approve=*) APPROVE=1; ONLY="${a#--approve=}" ;;
		*) echo "style_tour.sh: unknown option $a" >&2; exit 2 ;;
	esac
done

# Crawl: the street-level spots, each a sideways look and a creep forward
# (tools/shot_server.gd "+flicker", "+creep"), on Low as a slow laptop
# draws it, scored against docs/style_refs/flicker.json.
if [ -n "$FLICKER" ] || [ -n "$FLICKER_APPROVE" ]; then
	FDIR="$OUT/flicker"
	SCORES="$FDIR/scores.json"
	if [ -n "$FLICKER_APPROVE" ]; then
		[ -f "$SCORES" ] || { echo "style_tour.sh: no scores yet: run --flicker first" >&2; exit 1; }
		cp "$SCORES" docs/style_refs/flicker.json
		echo "Approved: docs/style_refs/flicker.json (commit it)"
		exit 0
	fi
	rm -rf "$FDIR"
	mkdir -p "$FDIR"
	FSPOTS=()
	STEMS=()
	for s in "t01_downtown+cast:0,0,0,-6,1.9" "t03_fitzroy+cast:-10,-473,315,-4,1.8" "t05_water_street:-170,495,312,-4,1.8" \
			"t07_allen_street:-494,-1252,295,-4,1.8" "t08_belvedere:383,-2669,118,-4,1.8" "t09_university_ave:-1710,-3434,204,-4,2.2" \
			"t11_farm_edge:-541,-1564,303,-2,1.6"; do
		n="${s%%:*}"
		for m in "+flicker" "+flicker+creep"; do
			FSPOTS+=("${n}${m}:${s#*:}")
			STEMS+=("$FDIR/${n}${m}")
		done
	done
	tools/shot.sh --stop >/dev/null 2>&1
	TCA_SHOT_DIR="$FDIR" tools/shot.sh --low --scale=0.6 --no-hud --size=1920x1080 "${FSPOTS[@]}" || echo "style_tour.sh: some flicker shots failed" >&2
	tools/shot.sh --stop >/dev/null 2>&1
	# Scores keyed by spot and kind: t01_downtown, t01_downtown_creep.
	python3 - "$FDIR" <<'PY'
import os, sys
d = sys.argv[1]
for f in os.listdir(d):
    if "+flicker+creep_f" in f:
        os.rename(os.path.join(d, f), os.path.join(d, f.replace("+cast", "").replace("+flicker+creep_f", "_creep+flicker_f")))
    elif "+flicker_f" in f and "+cast" in f:
        os.rename(os.path.join(d, f), os.path.join(d, f.replace("+cast", "")))
PY
	ARGS=()
	for st in "${STEMS[@]}"; do
		st="${st//+cast/}"
		st="${st/+flicker+creep/_creep+flicker}"
		ARGS+=("$st")
	done
	BASE=()
	[ -f docs/style_refs/flicker.json ] && BASE=(--baseline=docs/style_refs/flicker.json)
	python3 tools/flicker.py --save="$SCORES" "${BASE[@]}" "${ARGS[@]}"
	exit $?
fi

if [ -n "$APPROVE" ]; then
	python3 tools/style_sheet.py --approve "$NOW" "$REFS" ${ONLY//,/ } || exit 1
	echo "Approved: $REFS (commit the folder with what Joe approved)"
	exit 0
fi

# The tour's spots: game metres x,z, yaw (0 north, 90 west), pitch, lift.
# Every kind of place the game has; keep the list as it is so passes
# compare (add a spot at the end, never move one).
SPOTS=(
	"t01_downtown+cast:0,0,0,-6,1.9"
	"t02_sydney_above:0,60,0,-25,12"
	"t03_fitzroy+cast:-10,-473,315,-4,1.8"
	"t04_fitzroy_above:-40,-440,315,-14,12"
	"t05_water_street:-170,495,312,-4,1.8"
	"t06_kensington:497,-944,345,-4,1.8"
	"t07_allen_street:-494,-1252,295,-4,1.8"
	"t08_belvedere:383,-2669,118,-4,1.8"
	"t09_university_ave:-1710,-3434,204,-4,2.2"
	"t10_north_river:-1260,-315,22,-4,2.2"
	"t11_farm_edge:-541,-1564,303,-2,1.6"
	"t12_overview:-200,-300,0,-30,120"
)

mkdir -p "$NOW"
GODOT="${GODOT:-godot}"
RENDER=(env)
if [ -z "${DISPLAY:-}" ] && [ -f /opt/lavapipe/lvp_icd.json ]; then
	RENDER=(env VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24")
fi

if [ -n "$TOWN" ]; then
	export TCA_SHOT_DIR="$OUT/shots"
	tools/shot.sh --stop >/dev/null 2>&1
	tools/shot.sh "${SPOTS[@]}" || echo "style_tour.sh: some town shots failed" >&2
	for s in "${SPOTS[@]}"; do
		n="${s%%:*}"
		[ -f "$TCA_SHOT_DIR/$n.png" ] && cp "$TCA_SHOT_DIR/$n.png" "$NOW/${n%+cast}.png"
	done
	if [ -n "$LOW" ]; then
		tools/shot.sh --stop >/dev/null 2>&1
		LOWSPOTS=()
		for s in "${SPOTS[0]}" "${SPOTS[2]}" "${SPOTS[8]}"; do
			LOWSPOTS+=("low_${s}")
		done
		tools/shot.sh --low "${LOWSPOTS[@]}" || true
		for s in "${LOWSPOTS[@]}"; do
			n="${s%%:*}"
			[ -f "$TCA_SHOT_DIR/$n.png" ] && cp "$TCA_SHOT_DIR/$n.png" "$NOW/${n%+cast}.png"
		done
	fi
	tools/shot.sh --stop >/dev/null 2>&1
fi

if [ -n "$STUDIOS" ]; then
	"${RENDER[@]}" "$GODOT" --rendering-driver vulkan --resolution 1600x900 --path . \
		--script res://tools/prop_studio.gd -- --out="$OUT/props" >/dev/null 2>&1
	for f in "$OUT"/props/props_*.png; do [ -f "$f" ] && cp "$f" "$NOW/s_$(basename "$f")"; done
	"${RENDER[@]}" "$GODOT" --rendering-driver vulkan --resolution 1280x720 --path . \
		--script res://tools/uniform_studio.gd -- --out="$OUT/uniforms" --who=city,fip,medic,firefighter >/dev/null 2>&1
	for w in city fip medic firefighter; do
		[ -f "$OUT/uniforms/${w}_front.png" ] && cp "$OUT/uniforms/${w}_front.png" "$NOW/s_uniform_${w}.png"
	done
	"${RENDER[@]}" "$GODOT" --rendering-driver vulkan --resolution 1280x720 --path . \
		--script res://tools/car_studio.gd -- --out="$OUT/cars" --cars=civique,bucko,pony_gt,halfton,cps --views=front,side >/dev/null 2>&1
	for f in "$OUT"/cars/*_front.png "$OUT"/cars/*_side.png; do [ -f "$f" ] && cp "$f" "$NOW/s_car_$(basename "$f")"; done
fi

python3 tools/style_sheet.py "$NOW" "$REFS" "$OUT"
