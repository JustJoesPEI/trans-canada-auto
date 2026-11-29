---
name: style-pass
description: Run one style pass on Trans-Canada Auto - read the style and voice rules and the Fix-once ledger, run the style checker and the fixed style tour, fix the worst thing for the pass's theme within the drawing budgets, and show Joe approved-versus-now pictures. Use when Joe asks for a style pass, a refinement pass, "make it look better", or a new asset that must match the game's look (people, cars, props, buildings, UI, loading screens).
---

# A style pass

Joe doesn't want to repeat himself. Everything he has decided about the
look is written down; this pass applies it, improves one thing, and
records anything new he says. Follow these steps in order.

## 1. Read before touching anything

- `docs/style.md`: the rules, the palette, "How a style pass works",
  **"Fix once"** (every correction Joe has made: never undo one, never
  make him say one again) and "Tried with Joe".
- `docs/voice.md` if the pass touches any words.
- `docs/models.md` / `docs/world_art.md` for the drawing-cost rules of
  whatever you'll change.
- `CLAUDE.md` for the tools.

If the pass has no theme yet, pick the weakest thing on the last
approved tour (people and cars are the least finished at the time of
writing) and say which in one line.

## 2. Check and look

- `python3 tools/style_lint.py`: no errors allowed; read the warnings.
- `tools/style_tour.sh` (or `--town` / `--studios` for a narrower pass;
  `--low` adds Low-setting shots). Godot is needed: if `godot` isn't on
  the PATH, get the version in `.github/workflows/build.yml` the way the
  workflow does (check the checksum), then `godot --headless --path .
  --import`. In a cloud container it all draws in software: allow 20-40
  minutes; run it in the background.
- Look at `/tmp/tca-style/compare.jpg` yourself: approved (left) against
  now (right). Write down the three things that most break the rules.

## 3. Fix the worst thing first

- Change the source (the generator, the shader, the model code), never
  paint over a result. Keep to the palette in `docs/style.md`.
- Stay in budget: `model_budget.gd` after model changes, `world_budget.gd`
  after world changes, `memory_budget.gd` and `view_budget.gd` (Low) for
  anything drawn by the hundred. A look never costs graphics memory on
  Low; trade detail where it doesn't show.
- Re-shoot only the spots you touched (`tools/shot.sh`, or the studio),
  then the whole tour once at the end.
- Run `python3 tools/style_lint.py` again.

## 4. Show Joe, record what he says

- Send `/tmp/tca-style/compare.jpg` (and a close-up of what changed) with
  a short list: what changed, what it cost, what's still weakest.
- His verdict goes in `docs/style.md`:
  - liked: a row in "Tried with Joe" (Landed);
  - rejected: a row in "Didn't land" with the lesson;
  - a correction ("too red", "looks like Kenya"): a row in **"Fix once"**,
    and a rule in `tools/style_lint.py` if a script could catch it.
- Approve only what he names. "I approve the Civique and the Bucko" means
  `tools/style_tour.sh --approve=s_car_civique,s_car_bucko`, never the
  whole tour; note what and when in `docs/style_refs/approved/APPROVED.md`.
- When he approves the whole pass: `tools/style_tour.sh --approve`, and commit
  `docs/style_refs/approved/` with the work, so the next pass is judged
  against what he liked.

## Don't

- Don't undo a "Fix once" rule, even if it seems to help the pass.
- Don't buy, import or copy stock assets as they are.
- Don't add whole-screen filters or toy-like shapes.
- Don't push to `main` unless Joe asks; when you do, tell him the version
  (`CLAUDE.md`, "Pushing to main").
