// Round trips through a deployed relay next to plain requests to Cloudflare's edge
// over one kept connection. When both have the same tail, it is the line, not the relay.
//
//   node tool/latency.mjs wss://HOST/ws [seconds]
import https from "node:https";

const [url, seconds = "40"] = process.argv.slice(2);
const end = Date.now() + Number(seconds) * 1000;
const agent = new https.Agent({ keepAlive: true, maxSockets: 1 });

function get(host) {
  return new Promise((resolve, reject) => {
    https
      .get({ host, path: "/cdn-cgi/trace", agent }, (res) => {
        let body = "";
        res.on("data", (d) => (body += d)).on("end", () => resolve(body));
      })
      .on("error", reject);
  });
}

function report(name, times) {
  times.sort((a, b) => a - b);
  const at = (q) => Math.round(times[Math.min(times.length - 1, Math.floor(times.length * q))]);
  const slow = times.filter((t) => t > 100).length;
  console.log(`${name}: n=${times.length} p50=${at(0.5)} p95=${at(0.95)} p99=${at(0.99)} max=${at(1)} ms, over 100 ms: ${slow}`);
}

const host = new URL(url).host;
console.log("edge", (await get(host)).match(/colo=(\w+)/)?.[1]);

const relay = new Promise((resolve, reject) => {
  const times = [];
  const ws = new WebSocket(url);
  ws.onerror = () => reject(new Error("no relay"));
  ws.onopen = () => ws.send(JSON.stringify({ t: "hello", v: 1, sim: "probe", name: "probe" }));
  ws.onmessage = (e) => {
    const m = JSON.parse(e.data);
    if (m.t === "pong") return times.push(performance.now() - m.ts);
    const timer = setInterval(() => {
      if (Date.now() < end) return ws.send(JSON.stringify({ t: "ping", ts: performance.now() }));
      clearInterval(timer);
      setTimeout(() => (ws.close(), resolve(times)), 2000);
    }, 50);
  };
});
const edge = (async () => {
  const times = [];
  while (Date.now() < end) {
    const from = performance.now();
    await get(host);
    times.push(performance.now() - from);
    await new Promise((r) => setTimeout(r, Math.max(0, 50 - times.at(-1))));
  }
  return times;
})();
report("relay", await relay);
report("edge ", await edge);
agent.destroy();
