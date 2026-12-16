// The desktop backend opens a webview on whatever this serves.
// It passes the port to use in $PORT.
const page = `<!doctype html>
<html>
<head>
<meta charset="utf-8">
<title>Deno Desktop Minimal</title>
<style>body { font-family: system-ui, sans-serif; margin: 2rem; }</style>
</head>
<body>
<h1>Hello from Deno desktop</h1>
<p id="out">Loading...</p>
<script>
fetch("/api/hello").then((r) => r.json()).then((d) => {
  document.getElementById("out").textContent = d.message;
});
</script>
</body>
</html>`;

Deno.serve(
  { hostname: "127.0.0.1", port: Number(Deno.env.get("PORT") ?? "8787") },
  (request) => {
    const url = new URL(request.url);
    if (url.pathname === "/api/hello") {
      return Response.json({ message: `Deno ${Deno.version.deno} says hi` });
    }
    return new Response(page, {
      headers: { "content-type": "text/html; charset=utf-8" },
    });
  },
);
