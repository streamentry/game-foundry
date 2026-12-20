// Serves the Streamentry Puzzles catalog at https://runlumi.app/games/ and keeps
// the old workers.dev address alive as a permanent redirect to it.
//
// The static pages live in ./public at their site root. Requests under /games
// are mapped onto that root and answered from the ASSETS binding, so the page
// files need no rewriting. runlumi.app/ itself is served by the separate
// www.runlumi.app Worker and is not handled here.
//
// Every response from the catalog gets security headers, and a cache policy
// that suits the file: pages revalidate quickly so store links stay current,
// fonts and images (which change rarely and keep their names) cache for a week.

const MOUNT = "/games";
const ORIGIN = "https://runlumi.app";
const LEGACY_HOST = "streamentry-puzzles.4rqnf2gvxf.workers.dev";

export const SECURITY_HEADERS = {
  // The only script allowed is the zone's Cloudflare Web Analytics beacon (owner decision,
  // 2026-12-19). On a proxied zone it reports to /cdn-cgi/rum on this origin: connect-src 'self'.
  // The privacy page discloses it (tools/tests/test_puzzle_site.py checks that).
  "Content-Security-Policy":
    "default-src 'none'; script-src https://static.cloudflareinsights.com; connect-src 'self'; " +
    "style-src 'self'; img-src 'self'; font-src 'self'; " +
    "base-uri 'none'; form-action 'none'; frame-ancestors 'none'; upgrade-insecure-requests",
  "Strict-Transport-Security": "max-age=31536000; includeSubDomains",
  "X-Content-Type-Options": "nosniff",
  "X-Frame-Options": "DENY",
  "Referrer-Policy": "strict-origin-when-cross-origin",
  "Permissions-Policy": "camera=(), microphone=(), geolocation=(), interest-cohort=()",
  "Cross-Origin-Opener-Policy": "same-origin",
};

const LONG_CACHE = "public, max-age=604800, stale-while-revalidate=86400";
const PAGE_CACHE = "public, max-age=300, stale-while-revalidate=3600";
const TEXT_CACHE = "public, max-age=3600";

export function cacheControlFor(pathname) {
  if (/\.(?:woff2|webp|png|jpg|svg)$/.test(pathname)) return LONG_CACHE;
  if (/\.(?:txt|xml)$/.test(pathname)) return TEXT_CACHE;
  return PAGE_CACHE;
}

function movedTo(url) {
  return Response.redirect(`${ORIGIN}${MOUNT}${url.pathname === "/" ? "/" : url.pathname}${url.search}`, 301);
}

async function serve(request, env, inner, search) {
  const response = await env.ASSETS.fetch(new Request(new URL(`${inner}${search}`, request.url), request));
  const headers = new Headers(response.headers);
  for (const [name, value] of Object.entries(SECURITY_HEADERS)) headers.set(name, value);
  if (inner === "/") {
    headers.set("Content-Security-Policy", "default-src 'none'; script-src 'self' https://static.cloudflareinsights.com https://www.googletagmanager.com; connect-src 'self' https://www.google-analytics.com https://region1.google-analytics.com; img-src 'self' https://www.google-analytics.com https://www.googletagmanager.com; style-src 'self'; font-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'; upgrade-insecure-requests");
  }
  if (response.status === 200 || response.status === 304) {
    headers.set("Cache-Control", cacheControlFor(inner));
  }
  if (inner.endsWith(".txt") && !headers.get("Content-Type")?.includes("charset")) {
    headers.set("Content-Type", "text/plain; charset=utf-8");
  }
  return new Response(response.body, { status: response.status, statusText: response.statusText, headers });
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (url.hostname === LEGACY_HOST) {
      return movedTo(url);
    }

    if (url.pathname === MOUNT) {
      return Response.redirect(`${ORIGIN}${MOUNT}/${url.search}`, 301);
    }

    if (!url.pathname.startsWith(`${MOUNT}/`)) {
      return env.ASSETS.fetch(request);
    }

    if (request.method !== "GET" && request.method !== "HEAD") {
      return new Response("Method not allowed", { status: 405, headers: { Allow: "GET, HEAD" } });
    }

    const inner = url.pathname.slice(MOUNT.length);
    const lastSegment = inner.split("/").pop();
    if (!inner.endsWith("/") && !lastSegment.includes(".")) {
      return Response.redirect(`${ORIGIN}${MOUNT}${inner}/${url.search}`, 301);
    }

    return serve(request, env, inner, url.search);
  },
};
