import http from "node:http";

const port = Number(process.env.APP_PORT ?? 3000);
let lastTick = new Date();

setInterval(() => {
  lastTick = new Date();
  console.log(`worker tick ${lastTick.toISOString()}`);
}, 30_000);

http
  .createServer((req, res) => {
    if (req.url === "/health") {
      res.writeHead(200, { "content-type": "application/json" });
      res.end(JSON.stringify({ ok: true, lastTick }));
      return;
    }
    res.writeHead(404);
    res.end();
  })
  .listen(port, "0.0.0.0");
