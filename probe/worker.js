// Phase 1 probe: can a Cloudflare Worker fetch adsb.fi?
// It fetches one fixed URL (planes near Tampa International, a public spot) and
// reports the result. It accepts no input, so it can't be used as a proxy.
const FEED = "https://opendata.adsb.fi/api/v3/lat/27.98/lon/-82.53/dist/10";
let last = 0;

export default {
  async fetch(request) {
    const url = new URL(request.url);
    if (url.pathname !== "/probe") return new Response("Not found", { status: 404 });
    // adsb.fi allows 1 request/second in total, so hold to one every 2 seconds per instance
    if (Date.now() - last < 2000) return Response.json({ skipped: "too soon" }, { status: 429 });
    last = Date.now();
    const t0 = Date.now();
    const out = { time: new Date().toISOString(), colo: request.cf?.colo || "?" };
    try {
      const r = await fetch(FEED, { headers: { "User-Agent": "PlaneWatch/1.0 (personal home display)" } });
      out.status = r.status;
      const text = await r.text();
      try { out.planes = JSON.parse(text).ac?.length ?? null; } catch { out.body = text.slice(0, 200); }
    } catch (e) {
      out.status = 0; out.error = String(e);
    }
    out.ms = Date.now() - t0;
    return Response.json(out, { headers: { "Cache-Control": "no-store", "X-Robots-Tag": "noindex" } });
  },
};
