// pr-review-evidence host: password-gated evidence files on Cloudflare KV.
// PUT  /<session>/<file>  (Bearer ADMIN_TOKEN)        -> upload
// GET  /<session>/<file>?key=<password>               -> download (range-aware)
// The password is stateless: HMAC-SHA256(ADMIN_TOKEN, session), first 24 hex
// chars — the publish script computes the same value with openssl.
// KV over R2: no payment method required; limits (25 MB/value, 1 GB) fit
// evidence videos easily. KV is eventually consistent — a link can 404 at
// far edges for ~60s after publish.

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    const key = url.pathname.slice(1);
    if (!key || key.includes("..")) return new Response("not found", { status: 404 });

    if (req.method === "PUT") {
      if (req.headers.get("authorization") !== `Bearer ${env.ADMIN_TOKEN}`)
        return new Response("unauthorized", { status: 401 });
      await env.KV.put(key, req.body, {
        metadata: { contentType: req.headers.get("content-type") },
      });
      return new Response("ok");
    }

    if (url.searchParams.get("key") !== (await password(env.ADMIN_TOKEN, key.split("/")[0])))
      return new Response("unauthorized", { status: 401 });

    const { value, metadata } = await env.KV.getWithMetadata(key, "arrayBuffer");
    if (!value) return new Response("not found", { status: 404 });

    const headers = new Headers({
      "content-type": metadata?.contentType || "application/octet-stream",
      "accept-ranges": "bytes",
    });
    const m = req.headers.get("range")?.match(/^bytes=(\d+)-(\d*)$/);
    if (!m) return new Response(value, { headers });
    const start = Number(m[1]);
    const end = m[2] ? Number(m[2]) : value.byteLength - 1;
    if (start > end || start >= value.byteLength)
      return new Response("range not satisfiable", { status: 416 });
    headers.set("content-range", `bytes ${start}-${end}/${value.byteLength}`);
    return new Response(value.slice(start, end + 1), { status: 206, headers });
  },
};

async function password(secret, session) {
  const enc = new TextEncoder();
  const k = await crypto.subtle.importKey(
    "raw", enc.encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const sig = await crypto.subtle.sign("HMAC", k, enc.encode(session));
  return [...new Uint8Array(sig)].map((b) => b.toString(16).padStart(2, "0")).join("").slice(0, 24);
}
