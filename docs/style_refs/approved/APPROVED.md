# Approved style pictures

What Joe has approved, taken by `tools/style_tour.sh`. Every style pass is
compared against these; replace them only when Joe approves a pass
(`tools/style_tour.sh --approve`, or by hand for one item as below).

- **Cars: only the Civique hatch and the Fjord Bucko** (`s_car_civique_*`,
  `s_car_bucko_*`, front, side and rear), approved by Joe on 2026-11-29
  as in 0.1.155: "I approve the civic and the bronco, those are the only
  cars I approved". No other car is approved; the rest are brought to
  these two.
- **The Fjord Halfton 150** (`s_car_halfton_*`, front and side), approved
  by Joe on 2026-11-29 as in 0.1.161 ("approve"). The three reference cars
  are now the Civique, the Bucko and the Halfton.
- **Town spots, props and uniforms** (`t*`, `s_props_*`, `s_uniform_*`):
  the starting set, the game as released in 0.1.154 (Joe okayed it for
  main, not approved piece by piece). Taken at commit 77ff54b.

- **2026-11-29, commit 89a40f8:** 2 pictures approved by Joe (s_car_halfton_front, s_car_halfton_side ...). Say what in a
  line here: approve only what he named.

- **2026-11-30, commit e176181:** 6 pictures approved by Joe (s_car_bucko_front, s_car_bucko_side, s_car_civique_front, s_car_civique_side ...). Say what in a
  line here: approve only what he named.

- **2026-11-30: the three again, as they are now** (`s_car_civique_*`,
  `s_car_bucko_*`, `s_car_halfton_*`, front and side): the Civique 5%
  bigger, the Bucko rebuilt as the Halfton with a hardtop. Joe: "i
  approve". The old rear pictures of the Civique and the Bucko showed the
  cars before, so they're gone; the tour takes front and side.

- **2026-12-01, commit 9174a55: the buildings pass** (`t02_sydney_above`,
  `t04_fitzroy_above`, `t06_kensington`, `t07_allen_street`, the four on
  the before/now sheet Joe saw): every wall has a job, windows in the
  gables. Joe: "That looks good".

- **2026-12-01, commit 985cdc2: the whole buildings pass** (all twelve
  town spots, `t01`-`t12`, and the flicker scores, which went down at
  every spot): big boxes with a front, rows of windows far off, the
  sides' and backs' detail. Joe: "approve them all".

- **2027-01-02, commit 7b1dc71: the people pass** (faces, cloth, skin; the
  people studio's face and tee views and `t01_downtown`, `t03_fitzroy`
  with the cast, before and now). Joe: "Approve". No tour pictures were
  replaced: the tour's approved shots are taken without the cast.

- **2027-01-02, commit 76dcee4: the hair pass** (`people_studio.gd --
  --lineup=hair`, every style bare-headed, before and now). Joe:
  "Approve". No tour pictures replaced.

- **2027-01-02, commit 9e6de9a: the bob and long hair** (`people_studio.gd
  -- --lineup=hair --styles=1,3`, before and now). Joe: "Approve bob and
  long". No tour pictures replaced.
- **2027-01-02, commit a37d950: the clothing pass** (`people_studio.gd
  -- --lineup=tees`, and the jeans' seat, before and now): the prints'
  shirt colours, their wash, the TCA shield, jeans' stitching. Joe:
  "Approve and push to main". No tour pictures replaced.
- **2027-01-02, commits da28369 and bb87ed0: the fit** (`people_studio.gd
  -- --lineup=tops`, and `--who=tee --views=legs,seat`, before and now):
  looser trousers, tees and sleeves, and the crotch. Joe: "Approve the
  fit". No tour pictures replaced.
