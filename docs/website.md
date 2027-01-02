# playtca.ca

The game's own page, and the online server's name. Both are settings on
the domain (its DNS records), made once where the domain was bought.

## What it is

* **playtca.ca** is one page: the plate, the download button (to the
  itch.io page, which hands out the game and keeps it up to date), the
  latest version on the renewal sticker, what's in town, pictures, how to
  install on Windows, and the credits. Its words follow `docs/voice.md`,
  its look `docs/style.md` (the loading screens' prints on a dark ground,
  the visitor guide's contents on a paper card).
* **server.playtca.ca** is the online server. The game joins it by that
  name (`OnlineState.DEFAULT_HOST`), so the server can move without a new
  build: change the record, not the game. If the name can't be looked up
  (the record not made yet, or a bad day for someone's internet), the
  game uses the address it pointed to when the build was made
  (`OnlineState.DEFAULT_IP`), so nobody's locked out in between.

The page is `site/` (`index.html`, `site.css`, and its own screenshots in
`site/img/`, taken with `tools/shot.sh --size=1920x1080 --no-hud`: no
`+cast`, as `docs/style.md`'s Fix once says; the driver's seat with
`"mirrors": false` in `seat.json`, or the shot tool's own player stands
in the mirror); `tools/build_site.sh`
puts it together with the pictures and fonts from `branding/`, and
`.github/workflows/site.yml` sends it to GitHub Pages after every build on
`main` that passed, and whenever `site/` changes. It's free: GitHub Pages
serves public repositories at no cost.

To look at it before pushing:

    tools/build_site.sh /tmp/site 0.1.999

and open `/tmp/site/index.html` in a browser.

## Downloads and updates

* **The download** is the build's own zip on GitHub Releases: every build
  on `main` that passes puts `TransCanadaAuto-windows.zip` on a Release
  named for its version (`v0.1.N`, build.yml's "Put it on a GitHub
  Release"), and keeps the last ten. The page's buttons point at the
  newest one; itch.io is the small link under the big button, for people
  who'd rather the itch app kept it up to date. Free: Releases take files
  up to 2 GB and don't charge for downloads.
* **Patches.** Each Release also carries a patch from each of the five
  versions before it (`tools/make_patch.py`: `zstd --patch-from` on the
  exe, with its data inside, and small changed files whole). A patch is
  about the size of what changed: from 0.1.261 to 0.1.263, which added the
  town's sounds, 19.6 MB against a 196 MB zip; a build that only changes
  code, a few MB. Someone more than five versions behind gets the whole zip.
* **version.json** on the page (`tools/build_site.sh`) says the newest
  Release's version, zip and patches. The game asks for it on the title
  screen (`UpdateCheck`) and, if it's newer, gets on with it without
  asking: it downloads the patch from its own version if the Release has
  one, or else the whole zip, in the background, and makes the new files in
  `.update` beside the game on its own thread (a patch with the `zstd.exe`
  that ships beside the game, every file checked against the build's
  SHA-256; a patch that doesn't fit falls back to the whole zip), and starts a small batch file (`update.bat`,
  no window) that waits for the game to close, however it closes, and
  copies the new files over. The next time the player opens the game it's
  the new one. A sticker over the version says "v0.1.N ready" and offers
  "Restart now" for anyone who wants it sooner. Nothing is said while it
  downloads or if it goes wrong: it tries again next time. Saves are in
  the player's own folder (`user://`), not beside the game, so they stay put.
* Not checked in the editor, a dev build, or a copy the itch app installed
  (it has a `.itch` folder beside the game, and the itch app updates it
  itself). Where it can't update in place (not Windows, a folder it can't
  write to) the sticker offers the page instead.
* A copy the game updated itself never meets the Windows warning again:
  only files a browser downloaded carry the mark SmartScreen looks for.

## Setting it up (once)

### 1. Turn on GitHub Pages

In the trans-canada-auto repository on GitHub: **Settings** > **Pages**.

* **Source**: GitHub Actions.
* **Custom domain**: `playtca.ca`, then Save. (It'll say the DNS isn't
  right yet; that's step 2.)

Then **Actions** > **Website** > **Run workflow** once to put the page up.

### 2. The domain's records

Where you bought playtca.ca, find its **DNS** settings (sometimes "DNS
records", "Zone editor" or "Advanced DNS"). Delete any **A** record on the
bare domain (often shown as `@`, or blank) and any parking page or
forwarding it came with, then add these:

| Type | Name (host) | Value (points to) |
|---|---|---|
| A | `@` | `185.199.108.153` |
| A | `@` | `185.199.109.153` |
| A | `@` | `185.199.110.153` |
| A | `@` | `185.199.111.153` |
| CNAME | `www` | `justjoespei.github.io` |
| A | `server` | `159.89.123.220` |

The four A records are GitHub's, for the page. `www` makes www.playtca.ca
go to the same place. `server` is the online server's name.

Leave TTL at whatever it offers. Changes usually show within an hour,
sometimes a day.

### 3. Check it, and turn on HTTPS

* Back in **Settings** > **Pages**, it should say the DNS check passed.
  Tick **Enforce HTTPS** once it lets you (the certificate can take up to
  an hour after the DNS check passes).
* https://playtca.ca shows the page.
* The server: on any computer, `nslookup server.playtca.ca` answers
  `159.89.123.220`.

### 4. Lock the domain to your GitHub account (recommended)

So nobody else's GitHub page can claim playtca.ca: your GitHub picture >
**Settings** > **Pages** > **Add a domain**, `playtca.ca`. It shows a TXT
record to add (name like `_github-pages-challenge-justjoespei`); add it
where you added the others, then **Verify**.

## If the server moves

Change the `server` record to the new address, and `DEFAULT_IP` in
`scripts/net/online_state.gd` with it (and `SERVER_HOST` in the
repository's Actions variables, which is where the build sends the
server). Games already out there follow the record.
