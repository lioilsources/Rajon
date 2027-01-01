// The relay passes player input between devices playing one game of Rajón
// (docs/sit.md). No accounts, nothing stored, no player names in any log.
//
// It never runs the game. Every device simulates the same world and sends only what
// its player pressed; the relay passes that on in order.
//
// What it does own is the tick count per player. When somebody drops, the others must
// all stop using that player's input from the same tick on, or their worlds drift
// apart. The relay is the one place that knows which ticks it passed on.
//
// lib/game/net/lan_relay.dart is the same relay inside the app, for a game over Wi-Fi:
// a change of the rules here belongs there too.
//
// One Durable Object is one room, found by its code. Everything lives in memory: open
// sockets keep the object there, and a room without players is worth nothing.

import { DurableObject } from "cloudflare:workers";

const PROTOCOL = 1;
const MAX_PLAYERS = 8;
const MIN_PLAYERS = 2;
const MAX_MESSAGE = 8 << 10;
const MAX_NAME = 24;
const INPUT_HEADER = 5; // u32 first tick, u8 tick count
const ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"; // no 0/O, 1/I/L
const CODE = new RegExp(`^[${ALPHABET}]{5}$`);

/** Milliseconds, except the message budget. Tests pass their own in LIMITS. */
const LIMITS = {
  helloWait: 5_000,
  silence: 10_000, // nothing from a player for this long in a game: they are gone
  loading: 30_000, // the same right after the start, while slow phones build the world
  lobbyWait: 120_000, // the same in the lobby, where people leave the app to send the code
  msgsPerSec: 90,
  burst: 300,
};

/** Why a connection is refused; the app has the texts and reads the close reason. */
class Refusal extends Error {}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === "/healthz") return new Response("ok\n");
    if (url.pathname !== "/ws") return new Response("not found\n", { status: 404 });
    if (request.headers.get("Upgrade")?.toLowerCase() !== "websocket") {
      return new Response("websocket only\n", { status: 426 });
    }
    const ip = request.headers.get("CF-Connecting-IP") ?? "";
    if (env.CONNECTS && !(await env.CONNECTS.limit({ key: ip })).success) return refused("busy");

    const wanted = (url.searchParams.get("room") ?? "").toUpperCase();
    if (wanted) {
      if (!CODE.test(wanted)) return refused("notFound");
      return env.ROOMS.getByName(wanted).fetch(roomRequest(request, wanted, false));
    }
    for (let i = 0; i < 5; i++) {
      const code = randomCode();
      const res = await env.ROOMS.getByName(code).fetch(roomRequest(request, code, true));
      if (res.status !== 409) return res;
    }
    return refused("busy");
  },
};

/** The room needs its code and nothing else about the player, not even the address. */
function roomRequest(request, code, create) {
  const url = new URL("https://room/");
  url.searchParams.set("code", code);
  if (create) url.searchParams.set("create", "1");
  return new Request(url, { headers: { Upgrade: request.headers.get("Upgrade") } });
}

function randomCode() {
  let code = "";
  while (code.length < 5) {
    const [b] = crypto.getRandomValues(new Uint8Array(1));
    if (b < 256 - (256 % ALPHABET.length)) code += ALPHABET[b % ALPHABET.length];
  }
  return code;
}

function refused(reason) {
  const { 0: theirs, 1: ours } = new WebSocketPair();
  ours.accept();
  ours.close(1008, reason);
  return new Response(null, { status: 101, webSocket: theirs });
}

export class Room extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.limits = { ...LIMITS, ...env.LIMITS };
    this.clients = new Set(); // every open connection, also before its hello
    this.timer = null;
    this.reset();
  }

  reset() {
    this.sim = null; // build of the game rules: all players need the same one
    this.players = new Array(MAX_PLAYERS).fill(null);
    this.host = 0;
    this.running = false;
    this.started = 0;
  }

  async fetch(request) {
    const params = new URL(request.url).searchParams;
    const create = params.has("create");
    if (create && this.clients.size > 0) return new Response(null, { status: 409 });
    this.code = params.get("code");

    const { 0: theirs, 1: ws } = new WebSocketPair();
    ws.binaryType = "arraybuffer";
    ws.accept();
    const now = Date.now();
    const c = {
      ws,
      create,
      slot: -1, // no seat before the hello
      name: "",
      info: undefined,
      next: 0, // the next tick expected from this player
      rtt: 0, // ms there and back, as the player measured it
      seen: now,
      tokens: this.limits.burst,
      gone: false,
    };
    this.clients.add(c);
    this.timer ??= setInterval(() => this.watch(), Math.min(1000, this.limits.silence / 2));
    ws.addEventListener("message", (e) => this.receive(c, e.data));
    ws.addEventListener("close", () => this.drop(c));
    ws.addEventListener("error", () => this.drop(c));
    return new Response(null, { status: 101, webSocket: theirs });
  }

  receive(c, data) {
    if (c.gone) return;
    try {
      const now = Date.now();
      const { burst, msgsPerSec } = this.limits;
      c.tokens = Math.min(burst, c.tokens + ((now - c.seen) / 1000) * msgsPerSec) - 1;
      c.seen = now;
      if (c.tokens < 0) throw new Refusal("bad");
      if (typeof data !== "string") {
        if (data.byteLength > MAX_MESSAGE) throw new Refusal("bad");
        this.input(c, new Uint8Array(data));
        return;
      }
      if (data.length > MAX_MESSAGE) throw new Refusal("bad");
      const msg = parse(data);
      if (c.slot < 0) this.join(c, msg);
      else this.control(c, msg);
    } catch (e) {
      // Nothing about the message goes to the log, whatever broke.
      this.drop(c, e instanceof Refusal ? e.message : "bad");
    }
  }

  join(c, msg) {
    const name = typeof msg.name === "string" ? msg.name.trim() : "";
    const { sim } = msg;
    if (msg.t !== "hello" || !name || [...name].length > MAX_NAME) throw new Refusal("bad");
    if (typeof sim !== "string" || !sim || sim.length > 64) throw new Refusal("bad");
    if (msg.v !== PROTOCOL) throw new Refusal("version");
    if (c.create) this.sim = sim;
    if (this.sim === null) throw new Refusal("notFound");
    if (this.sim !== sim) throw new Refusal("version");
    if (this.running) throw new Refusal("running");
    const slot = this.players.indexOf(null);
    if (slot < 0) throw new Refusal("full");
    c.slot = slot;
    c.name = name;
    c.info = msg.info;
    this.players[slot] = c;
    this.announce();
  }

  control(c, msg) {
    switch (msg.t) {
      case "ping":
        // Everyone gets these with the start and works out the same input delay.
        c.rtt = Math.min(Math.max(uint(msg.rtt), 0), 2000);
        send(c, JSON.stringify({ t: "pong", ts: msg.ts ?? 0 }));
        break;
      case "start": {
        // A start from somebody who just lost the host seat, or twice, is no offence.
        const players = this.views();
        if (c.slot !== this.host || this.running || players.length < MIN_PLAYERS) return;
        this.running = true;
        this.started = Date.now();
        this.broadcast(null, JSON.stringify({ t: "start", data: msg.data, players }));
        break;
      }
      case "hash":
        if (this.running) {
          this.broadcast(c, JSON.stringify({ t: "hash", slot: c.slot, tick: uint(msg.tick), fp: uint(msg.fp) }));
        }
        break;
      default:
        throw new Refusal("bad");
    }
  }

  /**
   * Passes a run of ticks on: u32 first tick, u8 count, then bytes only the game
   * understands. The others get it with the sender's slot in front.
   */
  input(c, data) {
    if (c.slot < 0 || !this.running || data.length < INPUT_HEADER || data[4] === 0) throw new Refusal("bad");
    const first = new DataView(data.buffer, data.byteOffset).getUint32(0);
    if (first !== c.next) throw new Refusal("bad");
    c.next += data[4];
    const out = new Uint8Array(data.length + 1);
    out[0] = c.slot;
    out.set(data, 1);
    this.broadcast(c, out);
  }

  /** Takes c out, with a reason when it is us who ends it; the last one out closes the room. */
  drop(c, reason = "") {
    if (c.gone) return;
    c.gone = true;
    this.clients.delete(c);
    try {
      c.ws.close(reason ? 1008 : 1000, reason);
    } catch {
      // Already closed.
    }
    if (c.slot >= 0) {
      this.players[c.slot] = null;
      if (this.host === c.slot) this.host = Math.max(0, this.players.findIndex(Boolean));
      if (this.running) {
        // Sent after all of c's input, so everyone has every tick below this one.
        this.broadcast(null, JSON.stringify({ t: "left", slot: c.slot, tick: c.next, host: this.host }));
      } else {
        this.announce();
      }
    }
    // Nobody seated: the code is free again, unless its creator has yet to say hello.
    if (!this.players.some(Boolean)) this.reset();
    if (this.clients.size === 0) {
      clearInterval(this.timer);
      this.timer = null;
    }
  }

  /** Disconnects players who went silent: the others wait for their input. */
  watch() {
    const now = Date.now();
    const { helloWait, silence, loading, lobbyWait } = this.limits;
    const playing = now - this.started > loading ? silence : loading;
    for (const c of [...this.clients]) {
      const limit = c.slot < 0 ? helloWait : this.running ? playing : lobbyWait;
      if (now - c.seen > limit) this.drop(c);
    }
  }

  views() {
    return this.players.filter(Boolean).map(({ slot, name, rtt, info }) => ({ slot, name, rtt, info }));
  }

  /** Tells everyone in the lobby who is there and which slot is theirs. */
  announce() {
    const players = this.views();
    for (const p of this.players) {
      if (p) send(p, JSON.stringify({ t: "room", code: this.code, you: p.slot, host: this.host, players }));
    }
  }

  broadcast(except, data) {
    for (const p of this.players) if (p && p !== except) send(p, data);
  }
}

function send(c, data) {
  try {
    c.ws.send(data);
  } catch {
    // Closed under us; its close event takes the player out.
  }
}

function parse(data) {
  let msg;
  try {
    msg = JSON.parse(data);
  } catch {
    throw new Refusal("bad");
  }
  if (msg === null || typeof msg !== "object") throw new Refusal("bad");
  return msg;
}

/** Whole numbers only; the app closes on anything else. */
function uint(v) {
  return Number.isInteger(v) && v >= 0 && v <= 0xffffffff ? v : 0;
}
