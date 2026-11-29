#!/bin/bash
# The style tour: the same pictures every pass, so every pass is judged the
# same way and nothing drifts (docs/style.md, "How a style pass works").
#
#   tools/style_tour.sh                 town spots and the studios
#   tools/style_tour.sh --town          just the town spots
#   tools/style_tour.sh --studios       just the props, uniforms and cars
#   tools/style_tour.sh --low           the town on the Low setting too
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
APPROVE=""
ONLY=""
for a in "$@"; do
	case "$a" in
		--town) STUDIOS="" ;;
		--studios) TOWN="" ;;
		--low) LOW=1 ;;
		--approve) APPROVE=1 ;;
		--approve=*) APPROVE=1; ONLY="${a#--approve=}" ;;
		*) echo "style_tour.sh: unknown option $a" >&2; exit 2 ;;
	esac
done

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
