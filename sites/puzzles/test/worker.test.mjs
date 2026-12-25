// Routing tests for src/worker.js. Run: node --test sites/puzzles/test/
import { test } from "node:test";
import assert from "node:assert/strict";
import worker from "../src/worker.js";

// Stand-in for the ASSETS binding: records what the Worker asked for.
const assets = {
  calls: [],
  async fetch(request) {
    const url = new URL(request.url);
    this.calls.push(url.pathname + url.search);
    return new Response(`asset:${url.pathname}`, { status: 200 });
  },
};
const env = { ASSETS: assets };

async function get(path, host = "runlumi.app", method = "GET") {
  const response = await worker.fetch(new Request(`https://${host}${path}`, { method }), env);
  return { status: response.status, location: response.headers.get("Location"), body: await response.text() };
}

test("bare /games redirects to the trailing-slash home", async () => {
  const r = await get("/games");
  assert.equal(r.status, 301);
  assert.equal(r.location, "https://runlumi.app/games/");
});

test("/games/ serves the catalog index from the asset root", async () => {
  const r = await get("/games/");
  assert.equal(r.status, 200);
  assert.equal(r.body, "asset:/");
});

test("game pages keep their trailing slash and map to the asset root", async () => {
  const r = await get("/games/cribbage-table/");
  assert.equal(r.body, "asset:/cribbage-table/");
});

test("page without trailing slash is redirected inside /games", async () => {
  const r = await get("/games/cribbage-table");
  assert.equal(r.status, 301);
  assert.equal(r.location, "https://runlumi.app/games/cribbage-table/");
});

test("files with extensions are served without a redirect", async () => {
  assert.equal((await get("/games/style.css")).body, "asset:/style.css");
  assert.equal((await get("/games/cribbage-table/icon.png")).body, "asset:/cribbage-table/icon.png");
  assert.equal((await get("/games/llms.txt")).body, "asset:/llms.txt");
});

test("query strings survive the mapping", async () => {
  await get("/games/kakuro-compass/?lang=en");
  assert.equal(assets.calls.at(-1), "/kakuro-compass/?lang=en");
});

test("paths outside /games are passed to the assets binding unchanged", async () => {
  const r = await get("/robots.txt");
  assert.equal(r.body, "asset:/robots.txt");
  assert.equal(assets.calls.at(-1), "/robots.txt");
});

test("the legacy workers.dev host moves every path to runlumi.app/games", async () => {
  const host = "streamentry-puzzles.4rqnf2gvxf.workers.dev";
  assert.equal((await get("/", host)).location, "https://runlumi.app/games/");
  const r = await get("/kakuro-compass/?x=1", host);
  assert.equal(r.status, 301);
  assert.equal(r.location, "https://runlumi.app/games/kakuro-compass/?x=1");
});

test("non-GET methods are refused", async () => {
  const r = await get("/games/", "runlumi.app", "POST");
  assert.equal(r.status, 405);
});

test("catalog responses carry security headers", async () => {
  const response = await worker.fetch(new Request("https://runlumi.app/games/kakuro-compass/"), env);
  assert.match(response.headers.get("Content-Security-Policy"), /default-src 'none'/);
  assert.match(response.headers.get("Content-Security-Policy"), /frame-ancestors 'none'/);
  // Cloudflare Web Analytics uses same-origin /cdn-cgi/rum; Google Analytics runs sitewide.
  assert.match(response.headers.get("Content-Security-Policy"), /script-src[^;]*https:\/\/www\.googletagmanager\.com/);
  assert.match(response.headers.get("Content-Security-Policy"), /connect-src[^;]*https:\/\/\*\.google-analytics\.com/);
  assert.equal(response.headers.get("X-Content-Type-Options"), "nosniff");
  assert.equal(response.headers.get("Referrer-Policy"), "strict-origin-when-cross-origin");
  assert.match(response.headers.get("Strict-Transport-Security"), /max-age=31536000/);
});

// True when a policy directive lets a page call this address. Knows the two source forms the policy uses for other
// sites: an exact host, and "*." for any host below it.
function allows(policy, directive, address) {
  const sources = policy.split("; ").map((part) => part.split(" ")).find(([name]) => name === directive)?.slice(1) ?? [];
  const { origin, hostname } = new URL(address);
  return sources.some((source) =>
    source.startsWith("https://*.") ? hostname.endsWith(source.slice("https://*".length)) : source === origin);
}

test("a visit is counted on whichever Google Analytics host Google picks", async () => {
  const response = await worker.fetch(new Request("https://runlumi.app/games/"), env);
  const policy = response.headers.get("Content-Security-Policy");
  for (const directive of ["connect-src", "img-src"]) {
    for (const host of [
      "www.google-analytics.com",
      "region1.google-analytics.com",
      "analytics.google.com",
      "region1.analytics.google.com",
    ]) {
      assert.ok(allows(policy, directive, `https://${host}/g/collect`), `${directive} lets a visit reach ${host}`);
    }
    // Google's advertising hosts stay out: the site shows no ads and does not build audiences.
    for (const host of ["www.google.com", "stats.g.doubleclick.net", "ad.doubleclick.net", "google-analytics.com.example"]) {
      assert.ok(!allows(policy, directive, `https://${host}/g/collect`), `${directive} refuses ${host}`);
    }
  }
});

test("pages revalidate quickly; fonts and images cache for a week", async () => {
  const page = await worker.fetch(new Request("https://runlumi.app/games/"), env);
  assert.match(page.headers.get("Cache-Control"), /max-age=300\b/);
  const font = await worker.fetch(new Request("https://runlumi.app/games/fonts/atkinson-400.woff2"), env);
  assert.match(font.headers.get("Cache-Control"), /max-age=604800/);
  const icon = await worker.fetch(new Request("https://runlumi.app/games/kakuro-compass/icon-192.webp"), env);
  assert.match(icon.headers.get("Cache-Control"), /max-age=604800/);
  const llms = await worker.fetch(new Request("https://runlumi.app/games/llms.txt"), env);
  assert.match(llms.headers.get("Cache-Control"), /max-age=3600/);
  assert.match(llms.headers.get("Content-Type"), /charset=utf-8/i);
});

test("not-found pages keep their status and still get security headers", async () => {
  const missing = {
    async fetch() {
      return new Response("not found", { status: 404, headers: { "Content-Type": "text/html" } });
    },
  };
  const response = await worker.fetch(new Request("https://runlumi.app/games/no-such-game/"), { ASSETS: missing });
  assert.equal(response.status, 404);
  assert.equal(response.headers.get("X-Frame-Options"), "DENY");
  assert.equal(response.headers.get("Cache-Control"), null);
});
