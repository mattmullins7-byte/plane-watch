# Plane Watch

A page Matt's dad leaves open on his Windows laptop in Tampa. It tells him when a plane is about to fly over his house. Matt updates it remotely from Nashville.

**Audience:** Dad isn't technical and isn't a plane nerd. He hears planes and wonders what they are. Everything on screen is plain English, no jargon.

**Dad's device:** a Windows PC. Mac support isn't needed; don't spend effort on `helper.py` or the Mac start file.

**Accounts:** only Matt has Cloudflare and GitHub accounts. Dad never signs in to anything; he just opens a bookmarked link.

**How we work:** one phase at a time. Stop for Matt's OK after each phase. Matt does all account sign-ins; walk him through them step by step.

## Current files (the original local version)
- `planewatch.html`: the whole app in one file (Leaflet, OpenStreetMap tiles).
- `helper.ps1` (Windows) and `helper.py` (Mac): local servers on localhost:8757. They serve the page and fetch plane data from adsb.fi.
- `Start Plane Watch Windows.bat` / `Start Plane Watch Mac.command`: launch the helpers.
- `localhost:8757/?demo` runs simulated planes.
- Note: the page currently treats any host other than localhost/127.0.0.1 as demo mode. This must change when it's hosted.

## Plan
1. **Prove the hosting.** Code on GitHub, auto-deployed to a free Cloudflare Worker that serves the page and replaces the helpers as the data relay. First a tiny Worker that only fetches adsb.fi, run 10+ minutes. A cloud test once got a 403. If adsb.fi blocks the Worker, do NOT work around it: tell Matt and switch to the backup plan.
   - **Result (2026-12-28): FAILED.** Probe Worker (`probe/`) got HTTP 403 on 24 of 24 checks over 11 minutes (Cloudflare ATL, replies in 2-25 ms). adsb.fi itself sits behind Cloudflare and refuses requests from Workers; the same request from Matt's home connection returns 200. Treated as deliberate; no workaround attempted. We're on the **backup plan** below.
2. **Redesign.** Current look is rudimentary; Matt dislikes the colors (blue, magenta, pale green) and the map. Show 3 different mockups before building. Readable across a room on a laptop; works on a phone. Map switcher: satellite, dark, street. Check each tile source loads and its terms allow this use. Keep credits.
3. **Made for Dad.** Where to look (landmarks), plain-English sentence, fun facts, two tones, daily recap. Details below.
4. **Worldwide emergencies** (off by default).
5. **Airport alerts** (off by default).

### Phase 3: where to look
- Landmarks for each side of the house (N/E/S/W) are PRIVATE. See Privacy rules.
- They say where the plane is, not that he can see it. Never say "you'll see it".
- Base it on where the plane is from the house, never its heading alone. Predict its path over the next 2 minutes:
  - Stays on one side: "Look out [N landmark]" etc.
  - Stays in a corner: combine two, e.g. NE = "Look out [N], toward [E]".
  - Crosses sides: "Start at [W], it's heading toward [N]".
  - Nearly overhead: "Go outside and look straight up. It's coming from over [S]".
- Add how high to look: low, halfway up, or high.
- No flicker when a plane is near the line between directions (hysteresis).
- Landmarks are editable in Settings, each with its own wording, and stored only in his browser. No landmark set: use the plain direction.
- Setup link Matt can text him: fills in landmarks and settings. Data goes after the `#` so it never reaches the server. Ask before applying it.
- `?demo` uses made-up landmarks.

### Phase 3: plain English and fun facts
- One sentence: airline, from/to, typical seat count, and climbing / landing / passing through. Leave out anything unknown.
- One fun fact per plane from a facts file covering common aircraft types, airlines and airports seen around Tampa.
- Research each fact and save its source link. Skip any that can't be verified. Avoid records that change. Show Matt the list before it goes live.
- Don't repeat a fact until the others for that type are used. Use the build year when the feed has it.

### Phase 3: two tones
- Regular flyovers keep the current chime.
- "Worth a look" gets a clearly different tone: wide-bodies, military, helicopters, unusually low planes. Banner says why, e.g. "Military plane".
- Both at once: play only the special one. Test button and on/off for each.

### Phase 3: daily recap
- Total planes, farthest origin, lowest, biggest, repeat visitors ("over 6 times this month").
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
- **adsbdb.com**: routes and photos, called from the page. Routes can be outdated, so keep the `legOf()` check that hides routes that don't fit.
- Ruled out: airplanes.live (paid only), adsb.lol (500/day limit), Planespotters photos (closed to new users).
- **LiveATC** bans third-party use of its audio. Link only.

## Rules
- The repo and site may be public. Never commit or log a home address, coordinates, landmarks or keys.
- The house location is set on the page and stays in that browser. Round it before sending it to the relay (the page uses 2 decimals now).
- The Worker only accepts our page's specific requests. It must not be an open proxy.
- Ask search engines not to index the site.
- Keep: click-a-plane details, today's log, settings, the LiveATC link, `?demo`. Add every new alert type to `?demo`.
- When Matt pushes an update, Dad's open page refreshes itself without losing settings.
- Test every change, including all 8 directions, crossings and an overhead pass. Tell Matt what couldn't be verified live.

## Privacy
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
