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
