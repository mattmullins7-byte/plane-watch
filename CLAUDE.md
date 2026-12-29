# Plane Watch

A page Matt's dad leaves open on his Windows laptop in Tampa. It tells him when a plane is about to fly over his house. Matt updates it remotely from Nashville.

**Audience:** Dad isn't technical and isn't a plane nerd. He hears planes and wonders what they are. Everything on screen is plain English, no jargon.

**Dad's device:** a Windows PC. Mac support isn't needed; don't spend effort on `helper.py` or the Mac start file.

**Accounts:** only Matt has Cloudflare and GitHub accounts. Dad never signs in to anything; he just opens a bookmarked link.

**How we work:** one phase at a time. Stop for Matt's OK after each phase. (On 2026-12-28 Matt said to build Phases 3-5 in one go while he slept; all five phases are now built.) Matt does all account sign-ins; walk him through them step by step.

## How it's built (backup plan, since Phase 1 failed)
Dad runs a local helper; the page and facts file update themselves from this public GitHub repo (`mattmullins7-byte/plane-watch`).

- `app/`: **the only files that auto-update.** `planewatch.html` (the whole app, one file), `facts.json`, `manifest.json` (version + size + SHA-256 of the other two).
  - After ANY change to `app/`, run `tools/make-manifest.ps1` and commit the manifest with it. The helper refuses downloads that don't match; CI (`check.yml`) fails if the manifest is stale.
  - `app/**` is `-text` in `.gitattributes` so checksums match GitHub's bytes exactly. Don't change that.
  - Pushing to `main` reaches Dad within ~30 min (helper check) + up to 1 min (page checks `/version`, then reloads; settings live in localStorage so they survive).
- `windows/`: installed on Dad's PC; **never auto-updates.** Changing any of these means Dad needs a new download: tell Matt.
  - `helper.ps1`: localhost-only server on port 8757 (Windows PowerShell 5.1, keep it plain ASCII). Routes: `/`, `/facts.json`, `/version`, `/favicon.ico`, `/planes?lat&lon&dist` (rounded to 2 decimals, cached 4 s), `/sqk/7500|7600|7700` (cached 45 s), `/faa` (cached 90 s). Nothing else; no CORS headers; HttpListener rejects any Host other than localhost. All adsb.fi calls share one 1.1 s pacing clock and back off on errors (5 s doubling to 60 s).
  - Updates: asks the GitHub API for the newest commit on `main`, downloads `app/` at that exact commit from raw.githubusercontent.com, checks it against the manifest, swaps it in. Falls back to the current copy, then to `bundled/` (the copy from install).
  - `install.ps1` / `Install Plane Watch.bat`: copies to `%LOCALAPPDATA%\Programs\PlaneWatch`, desktop + Start menu icons, Apps list entry (HKCU), asks about starting with Windows. No admin. Re-running updates in place.
  - `uninstall.ps1` / `Uninstall Plane Watch.bat`: removes everything; refuses to delete a folder not named PlaneWatch containing helper.ps1.
- `tools/`: `make-manifest.ps1` (`-Check` to verify), `make-zip.ps1` (builds `dist/PlaneWatch.zip`), `make-icon.ps1`, `make-setup-link.ps1` (reads `private/setup.local.json`, writes the link to `private/setup-link.txt`, never prints it).
- **Installer releases:** push a tag `vX.Y.Z` and `release.yml` publishes the zip. Permanent link: https://github.com/mattmullins7-byte/plane-watch/releases/latest/download/PlaneWatch.zip
- **Released:** v1.0.0 on 2026-12-28 (the installer Dad gets). Verified end to end: a live GitHub update reached a test install in ~30 s; the zip from the permanent link installs and runs.
- Run repo scripts with `powershell -NoProfile -ExecutionPolicy Bypass -File ...` (scripts are blocked by default on this PC).
- **Testing env vars for the helper:** `PLANEWATCH_NOOPEN=1` (don't open a browser), `PLANEWATCH_UPDATE_BASE=<url of a folder like app/>` (update from there instead of GitHub), `PLANEWATCH_CHECK_SECONDS=15`, `PLANEWATCH_FEED=<url>`. Test installs with `install.ps1 -Target <scratch>\PlaneWatch -Desktop/-Startup/-Programs <scratch dirs> -NoRegistry -NoLaunch -Quiet`.
- The page treats any host other than localhost/127.0.0.1 as demo mode. `localhost:8757/?demo` runs simulated planes, made-up landmarks, a demo emergency (plus a one-off 7600 that must NOT alert), demo FAA items and two made-up past days. Demo keeps its own storage keys (suffix `demo`), so it never touches real settings.
- **Page storage (localStorage, his browser only):** `pw` settings (incl. landmarks `lm.N/E/S/W.{name,look}`), `pwlog` today's list, `pwdays` daily recap (60 days), `pwvisits` repeat visitors per month, `pwfacts` which facts were shown.
- **Tests:** a mock helper (node, serves `app/` and scripted `/planes`, `/sqk`, `/faa`, `/version`) on another port + puppeteer-core with Chrome. Never stop Matt's own installed helper on 8757 to test.
- **Facts:** `app/facts.json` has `seats` (wording that follows "with"), `aliases` (type code to fact pools), `facts` (pools `type:*`, `airline:<ICAO prefix>`, `airport:<IATA>`, `group:military|helicopter`; each `{id,text,source}`). `FACTS.md` is the human review list. Only facts found word-for-word on the source; no records, rankings, counts that change, or accidents. Spirit is left out (stopped flying 2026-05-02).

## Plan
1. **Prove the hosting.** Code on GitHub, auto-deployed to a free Cloudflare Worker that serves the page and replaces the helpers as the data relay. First a tiny Worker that only fetches adsb.fi, run 10+ minutes. A cloud test once got a 403. If adsb.fi blocks the Worker, do NOT work around it: tell Matt and switch to the backup plan.
   - **Result (2026-12-28): FAILED.** Probe Worker (`probe/`) got HTTP 403 on 24 of 24 checks over 11 minutes (Cloudflare ATL, replies in 2-25 ms). adsb.fi itself sits behind Cloudflare and refuses requests from Workers; the same request from Matt's home connection returns 200. Treated as deliberate; no workaround attempted. We're on the **backup plan** below. Probe Worker deleted.
2. **Redesign.** Current look is rudimentary; Matt dislikes the colors (blue, magenta, pale green) and the map. Show 3 different mockups before building. Readable across a room on a laptop; works on a phone. Map switcher: satellite, dark, street. Check each tile source loads and its terms allow this use. Keep credits.
3. **Made for Dad.** Where to look (landmarks), plain-English sentence, fun facts, two tones, daily recap. Details below.
4. **Worldwide emergencies** (off by default).
5. **Airport alerts** (off by default).

**Phases 3-5 built and pushed 2026-12-28** (96 automated browser checks pass: all 8 directions with and without landmarks, crossings, overhead passes, no-flicker, tones, setup link, recap, emergencies, FAA parsing incl. partial-closure filter, self-reload; plus a live run through the real helper). Not verifiable here: real sound output, real pop-ups, a real emergency or ground stop in the live feeds, Dad's laptop. Waiting on Matt: review `FACTS.md`, check the wording in `private/setup.local.json`, add the house location, then make the setup link.

### Phase 3: where to look
- Landmarks for each side of the house (N/E/S/W) are PRIVATE. See Privacy rules.
- They say where the plane is, not that he can see it. Never say "you'll see it".
- Base it on where the plane is from the house, never its heading alone. Predict its path over the next 2 minutes:
  - Stays on one side: "Look out [N landmark]" etc.
  - Stays in a corner: the corner's own landmark if one is set (optional NE/SE/SW/NW entries, only from the setup link), else combine two, e.g. NW = "Look over [N], toward [W]".
  - Crosses sides (Matt's wording): "Watch over [W], it will fly toward [E]". The start comes from that side's wording: "Look over X" -> "Watch over X", "Look towards X" -> "Watch from X". A corner with a landmark is used for the start or end, and it never says "from X toward X".
  - Nearly overhead: "Look straight up. It's coming from over [S]". Matt: never say "Go outside".
- Add how high to look: low, halfway up, or high.
- No flicker when a plane is near the line between directions (hysteresis).
- Landmarks are editable in Settings, each with its own wording, and stored only in his browser. No landmark set: use the plain direction.
- Setup link Matt can text him: fills in landmarks and settings. Data goes after the `#` so it never reaches the server. Ask before applying it.
- `?demo` uses made-up landmarks.

### Phase 3: plain English and fun facts
- One sentence: airline, from/to, typical seat count (cargo planes: "cargo plane that can carry about N tons" from `facts.json` `cargo`, never seats; detection in `isCargo()`), and climbing / landing / passing through. Leave out anything unknown.
- One fun fact per plane from a facts file covering common aircraft types, airlines and airports seen around Tampa.
- Research each fact and save its source link. Skip any that can't be verified. Avoid records that change. Show Matt the list before it goes live.
- Don't repeat a fact until the others for that type are used. Use the build year when the feed has it.

### Phase 3: two tones
- Regular flyovers keep the current chime.
- "Worth a look" gets a clearly different tone: wide-bodies, military, helicopters, unusually low planes. Banner says why, e.g. "Military plane".
- Both at once: play only the special one. Test button and on/off for each.

### Phase 3: daily recap
- Total planes, farthest origin, lowest, biggest (ranked by plane size from the `SIZE` table, not seats, so cargo widebodies count; old seat-based records lack `v:2` and get replaced), repeat visitors ("over 6 times this month").
- Shown in the evening, with past days to look back on. Stored only in his browser.
- Only count what it saw while running; say so if it was off part of the day.

### Phase 4: worldwide emergencies (off by default)
- Poll adsb.fi `/api/v2/sqk/7700`, `7600`, `7500` about once a minute each, spaced out.
- Show flight, type, location, code meaning (7700 general emergency, 7600 radio failure, 7500 hijacking). Clicking flies the map there, with an easy way back to the house.
- Require the code on 2 checks in a row before alerting. Say "squawking 7700"; never claim what happened.

### Phase 5: airport alerts (off by default)
- FAA feed (XML, US only, no CORS): https://nasstatus.faa.gov/api/airport-status-information. Poll every 2-5 minutes.
- Example: "BOS ground stop: thunderstorms, until 12:30 pm EST". Show the FAA's reason; never invent one.
- Cover ground stops, ground delays and real closures. Skip closures that only affect some aircraft (e.g. "CLSD TO NON SKED TRANSIENT GA").
- User picks airports, or all.

Flyovers always outrank emergency and airport alerts. Each alert type has its own on/off and sound setting.

## Data facts
- **adsb.fi** (https://opendata.adsb.fi): 1 request/second total, personal non-commercial use, credit link required, no CORS. Nearby planes: `/api/v3/lat/{lat}/lon/{lon}/dist/{nm}`.
- Poll nearby planes every 5 seconds or slower. Cache in the Worker so extra tabs don't multiply requests. Back off on errors. Stay under Cloudflare's free 100,000 requests/day.
- **Routes**: adsb.lol route files first (`https://vrs-standing-data.adsb.lol/routes/<first 2 letters>/<callsign>.json`, CORS open, multi-stop), adsbdb.com as backup. adsbdb was fully down (HTTP 500) on 2026-12-28, which left most planes with no route. Routes can be outdated, so keep the `legOf()` check that hides routes that don't fit. The `AIRLINES` table gives airline names and IATA flight numbers when no route is known.
- **adsbdb.com**: photos (and backup routes), called from the page. No photo when it is down.
- **Several planes at once**: the one that gets closest to the house in the next 30 s leads (`near30`), kept unless another is 0.25 mi closer; the next one is offered in an "Also flying over" button. The demo has Delta DAL1188 crossing the circle while Southwest comes overhead.
- Ruled out: airplanes.live (paid only), adsb.lol (500/day limit), Planespotters photos (closed to new users).
- **LiveATC** bans third-party use of its audio. Link only.
- **Map tiles (checked 2026-12-28, all load from localhost):** satellite = USGS National Map `USGSImageryOnly` (public domain; native zoom 16; credit "USDA, USGS The National Map"; open water has a few blank tiles). Dark = Stadia `alidade_smooth_dark` (free non-commercial; no key from localhost; public hosting would need a free Stadia account + domain). Street = OpenStreetMap standard (light use OK; keep credit visible; never prefetch). Ruled out: CARTO (needs key), Esri (terms unreadable), EOX (no confirmed XYZ URL).

## Design (Phase 2: "Field Guide", chosen by Matt)
Map fills the left; the plane's story on the right (Dad is used to Flightradar24's split). Paper #F4EFE6, card #FFFDF8, ink #1F1C17, soft #6B6358, line #DDD4C4, rust #9A3F1B (chip, accents), flame #E2643A (alert plane on map). Fraunces for headings, Source Sans 3 for text. Under 820 px wide it stacks: headline, where to look, map, details. Never blue, magenta or pale green. Mockups: https://claude.ai/artifact/4Qgo99iH2YiecjhMNMdfNn

## Rules
- The repo and site may be public. Never commit or log a home address, coordinates, landmarks or keys.
- The house location is set on the page and stays in that browser. Round it before sending it to the relay (the page uses 2 decimals now).
- The Worker only accepts our page's specific requests. It must not be an open proxy.
- Ask search engines not to index the site.
- Keep: click-a-plane details, today's log, settings, the LiveATC link, `?demo`. Add every new alert type to `?demo`.
- When Matt pushes an update, Dad's open page refreshes itself without losing settings.
- Test every change, including all 8 directions, crossings and an overhead pass. Tell Matt what couldn't be verified live.

## Privacy
- Stage files by name; never `git add -A`. A stray `PlaneWatch/` copy of the original zip (with the old real-area demo location) sits in the repo folder and is gitignored. Run the privacy grep on staged files before every commit.
- Real landmarks live only in `private/` (gitignored). Never copy them into the repo, this file, commit messages, logs or tool output shared elsewhere.
- Demo mode uses a made-up location (downtown Tampa) and made-up landmarks.

## Backup plan (only if Phase 1 fails)
Self-updating local version; then do Phases 2-5 on it.
- Keep `helper.ps1` on his laptop. On each start and every few hours it downloads the latest page and facts file from Matt's public GitHub repo over HTTPS, checks they're complete, and falls back to the last good copy if anything fails.
- Auto-update only those files, never the helper or Start file. If those change, tell Matt Dad needs a new download.
- The helper also relays the emergency and FAA feeds, limited to those exact addresses.
- Ship as one zip on GitHub Releases with a permanent "latest" download link.
- One-time "Install Plane Watch" file: copies everything to a permanent folder, makes a desktop icon, asks whether to start with Windows. No admin rights. Includes an uninstaller.
- Must stay double-click simple, nothing else to install.
