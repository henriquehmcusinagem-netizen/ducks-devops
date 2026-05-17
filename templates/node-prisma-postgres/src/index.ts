import express from "express";

const app = express();
const port = Number(process.env.APP_PORT ?? 3000);

app.get("/health", (_req, res) => {
  res.status(200).json({ ok: true });
});

app.get("/", (_req, res) => {
  res.status(200).json({ service: "node-prisma-postgres-template" });
});

app.listen(port, "0.0.0.0", () => {
  console.log(`app listening on port ${port}`);
});
