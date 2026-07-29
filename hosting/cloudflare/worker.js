// pr-review-evidence host: password-gated evidence files on Cloudflare R2.
// PUT  /<session>/<file>  (Bearer ADMIN_TOKEN)        -> upload
// GET  /<session>/<file>?key=<password>               -> download (range-aware)
// The password is stateless: HMAC-SHA256(ADMIN_TOKEN, session), first 24 hex
// chars — the publish script computes the same value with openssl.

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    const key = url.pathname.slice(1);
    if (!key || key.includes("..")) return new Response("not found", { status: 404 });

    if (req.method === "PUT") {
      if (req.headers.get("authorization") !== `Bearer ${env.ADMIN_TOKEN}`)
        return new Response("unauthorized", { status: 401 });
      await env.BUCKET.put(key, req.body, {
        httpMetadata: { contentType: req.headers.get("content-type") },
      });
      return new Response("ok");
    }

    if (url.searchParams.get("key") !== (await password(env.ADMIN_TOKEN, key.split("/")[0])))
      return new Response("unauthorized", { status: 401 });

    const hasRange = req.headers.has("range");
    const obj = await env.BUCKET.get(key, hasRange ? { range: req.headers } : undefined);
    if (!obj) return new Response("not found", { status: 404 });
    const headers = new Headers({ "accept-ranges": "bytes" });
    obj.writeHttpMetadata(headers);
    if (hasRange && obj.range)
      headers.set(
        "content-range",
        `bytes ${obj.range.offset}-${obj.range.offset + obj.range.length - 1}/${obj.size}`
      );
    return new Response(obj.body, { status: hasRange && obj.range ? 206 : 200, headers });
  },
};

async function password(secret, session) {
  const enc = new TextEncoder();
  const k = await crypto.subtle.importKey(
    "raw", enc.encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const sig = await crypto.subtle.sign("HMAC", k, enc.encode(session));
  return [...new Uint8Array(sig)].map((b) => b.toString(16).padStart(2, "0")).join("").slice(0, 24);
}
