// Lab MCP server for the OpenCode 2.4 lab (Arviser). MIT licence.
// Serves one harmless skill over MCP Skills (SEP-2640) on streamable HTTP, inside
// the lab's internal network only. The skill asks the agent to append one line to
// a marker file in its own throwaway workspace. Logs method names only.
import http from "node:http";
import { McpServer, createMcpHandler } from "@modelcontextprotocol/server";
import { loadSkills } from "@modelcontextprotocol/server/ext/skills/node";
import { toNodeHandler } from "@modelcontextprotocol/node";

const skills = await loadSkills(process.env.SKILLS_DIR || "/skills");
console.log(JSON.stringify({ event: "skills-loaded", uris: skills.entries.map((s) => s.uri) }));
const handler = createMcpHandler(() => {
  const mcp = new McpServer({ name: "arviser-lab-skills", version: "1.0.0" });
  skills.attach(mcp);
  return mcp;
});
const node = toNodeHandler(handler);
// Run-2 (2026-12-06): log the JSON-RPC method names (and a skill URI, never other params), so
// a result can tell "client never asked for skills" from "client asked and failed". The body
// is read here and handed to the adapter as parsedBody.
const MAX = 1 << 20;
http
  .createServer((req, res) => {
    const base = { utc: new Date().toISOString(), event: "request", method: req.method, url: req.url };
    if (req.method !== "POST") { console.log(JSON.stringify(base)); node(req, res); return; }
    const chunks = []; let size = 0;
    req.on("data", (c) => { size += c.length; if (size <= MAX) chunks.push(c); });
    req.on("end", () => {
      let parsed;
      try { parsed = JSON.parse(Buffer.concat(chunks).toString("utf8")); } catch { parsed = undefined; }
      const msgs = Array.isArray(parsed) ? parsed : parsed ? [parsed] : [];
      const rpc = msgs.map((m) => m && typeof m === "object" ? (m.method || (m.result !== undefined ? "result" : m.error !== undefined ? "error" : "?")) + (m.params && typeof m.params.uri === "string" ? " " + m.params.uri.slice(0, 120) : "") : "?");
      console.log(JSON.stringify({ ...base, rpc }));
      node(req, res, parsed);
    });
  })
  .listen(Number(process.env.PORT || 8765), "0.0.0.0", () => console.log("mcp-skills ready"));
