// Serves the Streamentry Puzzles catalog at https://runlumi.app/games/ and keeps
// the old workers.dev address alive as a permanent redirect to it.
//
// The static pages live in ./public at their site root. Requests under /games
// are mapped onto that root and answered from the ASSETS binding, so the page
// files and their relative links need no rewriting. runlumi.app/ itself is
// served by the separate www.runlumi.app Worker and is not handled here.

const MOUNT = "/games";
const ORIGIN = "https://runlumi.app";
const LEGACY_HOST = "streamentry-puzzles.4rqnf2gvxf.workers.dev";

function movedTo(url) {
  return Response.redirect(`${ORIGIN}${MOUNT}${url.pathname === "/" ? "/" : url.pathname}${url.search}`, 301);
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

    return env.ASSETS.fetch(new Request(new URL(`${inner}${url.search}`, url), request));
  },
};
