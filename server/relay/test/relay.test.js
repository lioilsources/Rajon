import assert from "node:assert/strict";
import { test } from "node:test";
import { setTimeout as sleep } from "node:timers/promises";
import { createTestHarness } from "wrangler";

/** The relay in the real Workers runtime, with its own limits. */
async function start(t, limits = {}) {
  const server = createTestHarness({
    workers: [{ configPath: new URL("../wrangler.jsonc", import.meta.url), vars: { LIMITS: limits } }],
  });
  t.after(() => server.close());
  const { url } = await server.listen();
  return `ws://${url.host}/ws`;
}

class Peer {
  constructor(url, room, sim, hello = {}) {
    this.queue = [];
    this.waiting = [];
    this.ws = new WebSocket(room ? `${url}?room=${room}` : url);
    this.ws.binaryType = "arraybuffer";
    this.ws.onmessage = (e) => this.push(typeof e.data === "string" ? JSON.parse(e.data) : new Uint8Array(e.data));
    this.ws.onclose = (e) => this.push({ closed: e.reason });
    this.ws.onopen = () => this.json({ t: "hello", v: 1, sim, name: "Test", ...hello });
  }
  push(m) {
    const w = this.waiting.shift();
    w ? w(m) : this.queue.push(m);
  }
  async read() {
    if (this.queue.length) return this.queue.shift();
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => reject(new Error("nothing came")), 5000);
      this.waiting.push((m) => (clearTimeout(timer), resolve(m)));
    });
  }
  json(m) {
    this.ws.send(JSON.stringify(m));
  }
  input(tick, count, body) {
    const data = new Uint8Array(5 + body.length);
    new DataView(data.buffer).setUint32(0, tick);
    data[4] = count;
    data.set(new TextEncoder().encode(body), 5);
    this.ws.send(data);
  }
  async expect(kind) {
    const m = await this.read();
    assert.equal(m.t, kind, `want ${kind}, got ${JSON.stringify(m)}`);
    return m;
  }
  async expectInput(slot, tick, body) {
    const m = await this.read();
    assert.ok(m instanceof Uint8Array, `want input, got ${JSON.stringify(m)}`);
    const at = new DataView(m.buffer, m.byteOffset).getUint32(1);
    assert.deepEqual([m[0], at, new TextDecoder().decode(m.subarray(6))], [slot, tick, body]);
  }
  async expectClosed(reason) {
    for (;;) {
      const m = await this.read();
      if ("closed" in m) return assert.equal(m.closed, reason);
    }
  }
}

/** Opens a room with two players and starts the game. */
async function pair(url) {
  const a = new Peer(url, "", "s1");
  const { code } = await a.expect("room");
  const b = new Peer(url, code.toLowerCase(), "s1");
  const lobby = await b.expect("room");
  assert.deepEqual([lobby.code, lobby.you, lobby.host, lobby.players.length], [code, 1, 0, 2]);
  await a.expect("room");
  a.json({ t: "start", data: { seed: 7 } });
  for (const p of [a, b]) assert.equal((await p.expect("start")).data.seed, 7);
  return { a, b, code };
}

test("input reaches the other player in order", async (t) => {
  const { a, b } = await pair(await start(t));
  a.input(0, 3, "abc");
  a.input(3, 3, "def");
  await b.expectInput(0, 0, "abc");
  await b.expectInput(0, 3, "def");
  b.input(0, 1, "x");
  await a.expectInput(1, 0, "x");
  a.json({ t: "hash", tick: 60, fp: 4294967295 });
  assert.deepEqual(await b.expect("hash"), { t: "hash", slot: 0, tick: 60, fp: 4294967295 });
});

test("leaving names the first missing tick", async (t) => {
  const { a, b } = await pair(await start(t));
  a.input(0, 3, "abc");
  a.input(3, 2, "de");
  a.ws.close();
  await b.expectInput(0, 0, "abc");
  await b.expectInput(0, 3, "de");
  assert.deepEqual(await b.expect("left"), { t: "left", slot: 0, tick: 5, host: 1 });
});

test("a skipped tick is refused", async (t) => {
  const { a } = await pair(await start(t));
  a.input(1, 1, "a");
  await a.expectClosed("bad");
});

test("refusals come with their reason", async (t) => {
  const url = await start(t);
  await new Peer(url, "ZZZZZ", "s1").expectClosed("notFound");
  await new Peer(url, "no code", "s1").expectClosed("notFound");
  await new Peer(url, "", "s1", { v: 2 }).expectClosed("version");
  await new Peer(url, "", "s1", { name: "x".repeat(25) }).expectClosed("bad");

  const a = new Peer(url, "", "s1");
  const { code } = await a.expect("room");
  await new Peer(url, code, "s2").expectClosed("version");
  for (let i = 1; i < 8; i++) await new Peer(url, code, "s1").expect("room");
  await new Peer(url, code, "s1").expectClosed("full");
});

test("a running game takes nobody in", async (t) => {
  const url = await start(t);
  const { code } = await pair(url);
  await new Peer(url, code, "s1").expectClosed("running");
});

test("the host seat moves on and a lone host cannot start", async (t) => {
  const url = await start(t);
  const a = new Peer(url, "", "s1");
  const { code } = await a.expect("room");
  const b = new Peer(url, code, "s1");
  await b.expect("room");
  a.ws.close();
  const m = await b.expect("room");
  assert.deepEqual([m.host, m.players.length], [1, 1]);
  b.json({ t: "start" });
  b.json({ t: "ping", ts: 5, rtt: 40 });
  assert.equal((await b.expect("pong")).ts, 5);
});

test("the start carries the measured round trips", async (t) => {
  const url = await start(t);
  const a = new Peer(url, "", "s1");
  const { code } = await a.expect("room");
  const b = new Peer(url, code, "s1");
  await b.expect("room");
  await a.expect("room");
  b.json({ t: "ping", ts: 1, rtt: 80 });
  await b.expect("pong");
  a.json({ t: "start", data: {} });
  assert.equal((await a.expect("start")).players[1].rtt, 80);
});

test("slow loading is no silence", async (t) => {
  const { a, b } = await pair(await start(t, { silence: 100 }));
  await sleep(400);
  a.input(0, 1, "a");
  await b.expectInput(0, 0, "a");
});

test("the lobby outlasts the silence of a game", async (t) => {
  const url = await start(t, { silence: 100 });
  const a = new Peer(url, "", "s1");
  const { code } = await a.expect("room");
  await sleep(400);
  await new Peer(url, code, "s1").expect("room");
});

test("a silent player is dropped and the empty room closes", async (t) => {
  const url = await start(t, { silence: 200, loading: 0 });
  const { a, b, code } = await pair(url);
  await a.expectClosed("");
  await b.expectClosed("");
  await new Peer(url, code, "s1").expectClosed("notFound");
});

test("a flood is cut off", async (t) => {
  const a = new Peer(await start(t, { burst: 5, msgsPerSec: 1 }), "", "s1");
  await a.expect("room");
  for (let i = 0; i < 10; i++) a.json({ t: "ping", ts: i });
  await a.expectClosed("bad");
});
