import { BUILDINGS, PLACES, PIER, ROADS, VEH, WATER } from "@/game/data";
import { forwardFromYaw, project, rightOf, type Cam } from "@/game/math";
import type { Actor, GameSim, Vehicle } from "@/game/sim";

const TONES = [
  { wall: "#3c3832", dark: "#2a2723", roof: "#4e453c" },
  { wall: "#4a342c", dark: "#2c1e1a", roof: "#6a4638" },
  { wall: "#24383c", dark: "#172428", roof: "#315055" },
  { wall: "#3a3428", dark: "#262016", roof: "#6a5a42" },
];

const queue: { key: number; draw: () => void }[] = [];

export function drawWorld(ctx: CanvasRenderingContext2D, sim: GameSim, w: number, h: number) {
  const cam = sim.camera();
  const amp = sim.reduceMotion ? 0 : sim.shake;
  cam.shakeX = (Math.random() - 0.5) * amp;
  cam.shakeY = (Math.random() - 0.5) * amp;

  ctx.clearRect(0, 0, w, h);
  const sky = ctx.createLinearGradient(0, 0, 0, h);
  sky.addColorStop(0, "#1a2428");
  sky.addColorStop(1, "#14120f");
  ctx.fillStyle = sky;
  ctx.fillRect(0, 0, w, h);

  polyRect(ctx, cam, { x: 0, y: 0, w: 2000, h: 1320 }, "#1e2822");
  polyRect(ctx, cam, WATER, "#143f46");
  bandWater(ctx, cam, sim.time);
  polyRect(ctx, cam, PIER, "#6b5344");
  for (const road of ROADS) polyRect(ctx, cam, road, "#2c2a26");
  for (const road of ROADS) roadMarks(ctx, cam, road);

  queue.length = 0;
  for (const b of BUILDINGS) {
    queue.push({ key: b.x + b.y + b.w + b.h, draw: () => building(ctx, cam, b) });
  }
  for (const place of PLACES) {
    queue.push({
      key: place.x + place.y + 8,
      draw: () => kiosk(ctx, cam, place.x, place.y, place.name),
    });
  }
  for (const v of sim.vehicles) {
    queue.push({ key: v.x + v.y, draw: () => vehicle(ctx, cam, v, sim) });
  }
  const riding = sim.player.vehicleId != null && !sim.player.onDeck;
  if (!riding) {
    queue.push({
      key: sim.player.x + sim.player.y + 0.2,
      draw: () => person(ctx, cam, sim.player.x, sim.player.y, sim.player.yaw, sim.outfit, true, sim.player.invuln, sim.player.flash),
    });
  }
  for (const a of sim.actors) {
    if (a.vehicleId != null) continue;
    queue.push({
      key: a.x + a.y,
      draw: () => actor(ctx, cam, a),
    });
  }
  for (const s of sim.shots) {
    if (!s.on) continue;
    queue.push({
      key: s.x + s.y + s.z,
      draw: () => shot(ctx, cam, s.x, s.y, s.z, s.kind),
    });
  }
  queue.sort((a, b) => a.key - b.key);
  for (const item of queue) item.draw();

  for (const p of sim.particles) {
    if (!p.on) continue;
    const q = project(p.x, p.y, p.z, cam);
    ctx.globalAlpha = Math.max(0, p.ttl / p.max);
    ctx.fillStyle = p.color;
    ctx.beginPath();
    ctx.arc(q.sx, q.sy, p.size * cam.zoom, 0, Math.PI * 2);
    ctx.fill();
    ctx.globalAlpha = 1;
  }

  const mark = sim.marker();
  if (mark) beacon(ctx, cam, mark.x, mark.y, sim.time);

  for (const f of sim.floaters) {
    const q = project(f.x, f.y, 30 + (1.1 - f.ttl) * 20, cam);
    ctx.globalAlpha = Math.max(0, f.ttl);
    ctx.fillStyle = "#f4efe4";
    ctx.font = "700 14px Manrope, sans-serif";
    ctx.textAlign = "center";
    ctx.fillText(f.text, q.sx, q.sy);
    ctx.globalAlpha = 1;
  }

  if (sim.playing && sim.player.vehicleId == null) reticle(ctx, cam, sim);
  minimap(ctx, sim, w);
  if (sim.player.flash > 0) {
    ctx.fillStyle = `rgba(226, 91, 42, ${sim.player.flash * 1.4})`;
    ctx.fillRect(0, 0, w, h);
  } else if (sim.player.hp < 32 && sim.playing) {
    const g = ctx.createRadialGradient(w / 2, h / 2, w * 0.2, w / 2, h / 2, w * 0.6);
    g.addColorStop(0, "rgba(0,0,0,0)");
    g.addColorStop(1, "rgba(90, 24, 16, 0.45)");
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, w, h);
  }
}

function polyRect(
  ctx: CanvasRenderingContext2D,
  cam: Cam,
  rect: { x: number; y: number; w: number; h: number },
  color: string,
) {
  const p = [
    project(rect.x, rect.y, 0, cam),
    project(rect.x + rect.w, rect.y, 0, cam),
    project(rect.x + rect.w, rect.y + rect.h, 0, cam),
    project(rect.x, rect.y + rect.h, 0, cam),
  ];
  ctx.beginPath();
  ctx.moveTo(p[0].sx, p[0].sy);
  for (let i = 1; i < 4; i++) ctx.lineTo(p[i].sx, p[i].sy);
  ctx.closePath();
  ctx.fillStyle = color;
  ctx.fill();
}

function bandWater(ctx: CanvasRenderingContext2D, cam: Cam, time: number) {
  ctx.save();
  ctx.globalAlpha = 0.35;
  for (let i = 0; i < 4; i++) {
    const y = 1340 + i * 36 + Math.sin(time * 0.8 + i) * 4;
    const a = project(40, y, 0, cam);
    const b = project(1960, y, 0, cam);
    ctx.strokeStyle = "#1f7c86";
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.moveTo(a.sx, a.sy);
    ctx.lineTo(b.sx, b.sy);
    ctx.stroke();
  }
  ctx.restore();
}

function roadMarks(
  ctx: CanvasRenderingContext2D,
  cam: Cam,
  road: { x: number; y: number; w: number; h: number },
) {
  ctx.save();
  ctx.strokeStyle = "rgba(244, 239, 228, 0.28)";
  ctx.lineWidth = 1.5;
  ctx.setLineDash([8, 10]);
  const horiz = road.w > road.h;
  const a = horiz
    ? project(road.x + 8, road.y + road.h / 2, 0, cam)
    : project(road.x + road.w / 2, road.y + 8, 0, cam);
  const b = horiz
    ? project(road.x + road.w - 8, road.y + road.h / 2, 0, cam)
    : project(road.x + road.w / 2, road.y + road.h - 8, 0, cam);
  ctx.beginPath();
  ctx.moveTo(a.sx, a.sy);
  ctx.lineTo(b.sx, b.sy);
  ctx.stroke();
  ctx.restore();
}

function building(
  ctx: CanvasRenderingContext2D,
  cam: Cam,
  b: { x: number; y: number; w: number; h: number; z: number; tone: number },
) {
  const tone = TONES[b.tone] ?? TONES[0];
  const corners = [
    { x: b.x, y: b.y },
    { x: b.x + b.w, y: b.y },
    { x: b.x + b.w, y: b.y + b.h },
    { x: b.x, y: b.y + b.h },
  ];
  prism(ctx, cam, corners, b.z, tone.wall, tone.dark, tone.roof, true);
}

function kiosk(ctx: CanvasRenderingContext2D, cam: Cam, x: number, y: number, name: string) {
  const corners = [
    { x: x - 8, y: y - 8 },
    { x: x + 8, y: y - 8 },
    { x: x + 8, y: y + 8 },
    { x: x - 8, y: y + 8 },
  ];
  prism(ctx, cam, corners, 26, "#3a342c", "#221e19", "#e25b2a", false);
  const p = project(x, y, 40, cam);
  ctx.fillStyle = "#f4efe4";
  ctx.font = "600 11px Unbounded, sans-serif";
  ctx.textAlign = "center";
  ctx.fillText(name.toUpperCase(), p.sx, p.sy);
}

function prism(
  ctx: CanvasRenderingContext2D,
  cam: Cam,
  corners: { x: number; y: number }[],
  height: number,
  wall: string,
  dark: string,
  roof: string,
  windows: boolean,
) {
  const bot = corners.map((c) => project(c.x, c.y, 0, cam));
  const top = corners.map((c) => project(c.x, c.y, height, cam));
  const faces = [0, 1, 2, 3]
    .map((i) => ({ i, key: corners[i].x + corners[i].y + corners[(i + 1) % 4].x + corners[(i + 1) % 4].y }))
    .sort((a, b) => a.key - b.key);
  faces.forEach((face, idx) => {
    const i = face.i;
    const j = (i + 1) % 4;
    ctx.beginPath();
    ctx.moveTo(bot[i].sx, bot[i].sy);
    ctx.lineTo(bot[j].sx, bot[j].sy);
    ctx.lineTo(top[j].sx, top[j].sy);
    ctx.lineTo(top[i].sx, top[i].sy);
    ctx.closePath();
    ctx.fillStyle = idx % 2 === 0 ? dark : wall;
    ctx.fill();
    if (windows && height > 40) {
      ctx.fillStyle = "rgba(240, 195, 106, 0.8)";
      for (let t = 0.25; t <= 0.75; t += 0.25) {
        const wx = bot[i].sx + (bot[j].sx - bot[i].sx) * t;
        const wy = bot[i].sy + (bot[j].sy - bot[i].sy) * t;
        const tx = top[i].sx + (top[j].sx - top[i].sx) * t;
        const ty = top[i].sy + (top[j].sy - top[i].sy) * t;
        ctx.fillRect((wx + tx) / 2 - 1.5, (wy + ty) / 2 - 2, 3, 4);
      }
    }
  });
  ctx.beginPath();
  ctx.moveTo(top[0].sx, top[0].sy);
  for (let i = 1; i < 4; i++) ctx.lineTo(top[i].sx, top[i].sy);
  ctx.closePath();
  ctx.fillStyle = roof;
  ctx.fill();
}

function mixDirt(hex: string, dirt: number) {
  const n = Number.parseInt(hex.slice(1), 16);
  const r = (n >> 16) & 255;
  const g = (n >> 8) & 255;
  const b = n & 255;
  const t = Math.max(0, Math.min(1, dirt / 130));
  const rr = Math.round(r * (1 - t) + 92 * t);
  const gg = Math.round(g * (1 - t) + 70 * t);
  const bb = Math.round(b * (1 - t) + 42 * t);
  return `rgb(${rr},${gg},${bb})`;
}

function vehicle(ctx: CanvasRenderingContext2D, cam: Cam, v: Vehicle, sim: GameSim) {
  const spec = VEH[v.kind];
  const height = v.alive ? spec.height : spec.height * 0.35;
  const color = v.alive ? mixDirt(v.color, v.dirt) : "#2a241c";
  const f = forwardFromYaw(v.yaw);
  const r = rightOf(f);
  const L = spec.length / 2;
  const W = spec.width / 2;
  const corners = [
    { x: v.x + f.x * L + r.x * W, y: v.y + f.y * L + r.y * W },
    { x: v.x + f.x * L - r.x * W, y: v.y + f.y * L - r.y * W },
    { x: v.x - f.x * L - r.x * W, y: v.y - f.y * L - r.y * W },
    { x: v.x - f.x * L + r.x * W, y: v.y - f.y * L + r.y * W },
  ];
  const shadow = project(v.x, v.y, 0, cam);
  ctx.fillStyle = "rgba(0,0,0,0.28)";
  ctx.beginPath();
  ctx.ellipse(shadow.sx, shadow.sy + 6, spec.length * 0.45 * cam.zoom, spec.width * 0.28 * cam.zoom, 0, 0, Math.PI * 2);
  ctx.fill();
  const roof = v.kind === "boat" ? "#6b5344" : shade(color, 1.15);
  prism(ctx, cam, corners, height, color, shade(color, 0.72), roof, false);
  if (!v.alive) return;
  if (v.kind === "tankS" || v.kind === "tankL") {
    const tf = forwardFromYaw(v.turret);
    const nose = project(v.x + tf.x * spec.length * 0.46, v.y + tf.y * spec.length * 0.46, height + 8, cam);
    const base = project(v.x, v.y, height + 8, cam);
    ctx.strokeStyle = "#14120f";
    ctx.lineWidth = 4 * cam.zoom;
    ctx.beginPath();
    ctx.moveTo(base.sx, base.sy);
    ctx.lineTo(nose.sx, nose.sy);
    ctx.stroke();
    ctx.fillStyle = "#2c3328";
    ctx.beginPath();
    ctx.arc(base.sx, base.sy, 7 * cam.zoom, 0, Math.PI * 2);
    ctx.fill();
  }
  const lamp = project(v.x + f.x * L * 0.92, v.y + f.y * L * 0.92, height * 0.4, cam);
  ctx.fillStyle = "#f0c36a";
  ctx.beginPath();
  ctx.arc(lamp.sx, lamp.sy, 2.2 * cam.zoom, 0, Math.PI * 2);
  ctx.fill();
  if (sim.player.vehicleId === v.id && !sim.player.onDeck) {
    const head = project(v.x - f.x * 4, v.y - f.y * 4, height + 10, cam);
    ctx.fillStyle = "#e6b597";
    ctx.beginPath();
    ctx.arc(head.sx, head.sy, 4 * cam.zoom, 0, Math.PI * 2);
    ctx.fill();
  }
}

function shade(rgbOrHex: string, m: number) {
  if (rgbOrHex.startsWith("rgb")) {
    const nums = rgbOrHex.match(/\d+/g)?.map(Number) ?? [80, 80, 80];
    return `rgb(${Math.min(255, (nums[0] ?? 0) * m)},${Math.min(255, (nums[1] ?? 0) * m)},${Math.min(255, (nums[2] ?? 0) * m)})`;
  }
  const n = Number.parseInt(rgbOrHex.slice(1), 16);
  const r = Math.min(255, ((n >> 16) & 255) * m);
  const g = Math.min(255, ((n >> 8) & 255) * m);
  const b = Math.min(255, (n & 255) * m);
  return `rgb(${r | 0},${g | 0},${b | 0})`;
}

const OUTFITS = ["#e25b2a", "#f4efe4", "#1c1916"];
const HAIR = ["#2a211c", "#2a211c", "#f0c36a"];

function person(
  ctx: CanvasRenderingContext2D,
  cam: Cam,
  x: number,
  y: number,
  yaw: number,
  outfit: number,
  hero: boolean,
  invuln = 0,
  flash = 0,
) {
  if (hero && invuln > 0 && Math.floor(invuln * 12) % 2 === 0) return;
  const feet = project(x, y, 0, cam);
  const head = project(x, y, 22, cam);
  ctx.fillStyle = "rgba(0,0,0,0.3)";
  ctx.beginPath();
  ctx.ellipse(feet.sx, feet.sy, 8 * cam.zoom, 4.5 * cam.zoom, 0, 0, Math.PI * 2);
  ctx.fill();
  ctx.strokeStyle = flash > 0 ? "#f4efe4" : (OUTFITS[outfit] ?? OUTFITS[0]);
  ctx.lineWidth = (hero ? 6 : 5) * cam.zoom;
  ctx.lineCap = "round";
  ctx.beginPath();
  ctx.moveTo(feet.sx, feet.sy);
  ctx.lineTo(head.sx, head.sy);
  ctx.stroke();
  ctx.fillStyle = "#e6b597";
  ctx.beginPath();
  ctx.arc(head.sx, head.sy, (hero ? 5 : 4) * cam.zoom, 0, Math.PI * 2);
  ctx.fill();
  ctx.fillStyle = HAIR[outfit] ?? HAIR[0];
  ctx.beginPath();
  ctx.arc(head.sx, head.sy - 1.5 * cam.zoom, 3.2 * cam.zoom, Math.PI, Math.PI * 2);
  ctx.fill();
  if (outfit === 1) {
    ctx.fillStyle = "#164e56";
    ctx.fillRect(head.sx - 5 * cam.zoom, head.sy - 6 * cam.zoom, 10 * cam.zoom, 3 * cam.zoom);
  }
  const f = forwardFromYaw(yaw);
  const muzzle = project(x + f.x * 16, y + f.y * 16, 14, cam);
  const hand = project(x, y, 14, cam);
  ctx.strokeStyle = "#14120f";
  ctx.lineWidth = 2 * cam.zoom;
  ctx.beginPath();
  ctx.moveTo(hand.sx, hand.sy);
  ctx.lineTo(muzzle.sx, muzzle.sy);
  ctx.stroke();
  if (hero) {
    ctx.strokeStyle = "rgba(226,91,42,0.85)";
    ctx.lineWidth = 1.5;
    ctx.beginPath();
    ctx.ellipse(feet.sx, feet.sy, 11 * cam.zoom, 6 * cam.zoom, 0, 0, Math.PI * 2);
    ctx.stroke();
  }
}

function actor(ctx: CanvasRenderingContext2D, cam: Cam, a: Actor) {
  if (a.dead) {
    const p = project(a.x, a.y, 2, cam);
    ctx.globalAlpha = Math.max(0.2, a.deadTtl / 2.4);
    ctx.fillStyle = "#2a211c";
    ctx.beginPath();
    ctx.ellipse(p.sx, p.sy, 10, 4, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.globalAlpha = 1;
    return;
  }
  const outfit = a.kind === "hostile" ? 2 : a.kind === "crew" ? 0 : a.kind === "vip" || a.kind === "fare" ? 1 : 1;
  person(ctx, cam, a.x, a.y, a.yaw, outfit, false, 0, a.flash);
  if (a.kind === "hostile" || a.kind === "vip" || a.kind === "fare") {
    const p = project(a.x, a.y, 36, cam);
    ctx.fillStyle = a.kind === "hostile" ? "#e25b2a" : "#f0c36a";
    ctx.fillRect(p.sx - 2, p.sy, 4, 4);
  }
}

function shot(
  ctx: CanvasRenderingContext2D,
  cam: Cam,
  x: number,
  y: number,
  z: number,
  kind: string,
) {
  const p = project(x, y, z, cam);
  if (kind === "mine") {
    ctx.fillStyle = "#14120f";
    ctx.beginPath();
    ctx.arc(p.sx, p.sy, 5, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = "#e25b2a";
    ctx.fillRect(p.sx - 1, p.sy - 4, 2, 3);
    return;
  }
  const color = kind === "flame" ? "#e25b2a" : kind === "rocket" || kind === "shell" ? "#f0c36a" : "#f4efe4";
  ctx.fillStyle = color;
  ctx.beginPath();
  ctx.arc(p.sx, p.sy, kind === "flame" ? 6 : kind === "nade" ? 4 : 2.5, 0, Math.PI * 2);
  ctx.fill();
}

function beacon(ctx: CanvasRenderingContext2D, cam: Cam, x: number, y: number, time: number) {
  const bob = Math.sin(time * 4) * 6;
  const p = project(x, y, 36 + bob, cam);
  ctx.fillStyle = "#f0c36a";
  ctx.beginPath();
  ctx.moveTo(p.sx, p.sy - 10);
  ctx.lineTo(p.sx + 7, p.sy);
  ctx.lineTo(p.sx, p.sy + 10);
  ctx.lineTo(p.sx - 7, p.sy);
  ctx.closePath();
  ctx.fill();
  const g = project(x, y, 0, cam);
  ctx.strokeStyle = "rgba(240,195,106,0.8)";
  ctx.beginPath();
  ctx.ellipse(g.sx, g.sy, 14, 7, 0, 0, Math.PI * 2);
  ctx.stroke();
}

function reticle(ctx: CanvasRenderingContext2D, cam: Cam, sim: GameSim) {
  const dir = forwardFromYaw(sim.player.yaw);
  const p = project(sim.player.x + dir.x * 70, sim.player.y + dir.y * 70, 12, cam);
  ctx.strokeStyle = "rgba(244,239,228,0.8)";
  ctx.lineWidth = 1.5;
  ctx.beginPath();
  ctx.moveTo(p.sx - 6, p.sy);
  ctx.lineTo(p.sx - 2, p.sy);
  ctx.moveTo(p.sx + 2, p.sy);
  ctx.lineTo(p.sx + 6, p.sy);
  ctx.moveTo(p.sx, p.sy - 6);
  ctx.lineTo(p.sx, p.sy - 2);
  ctx.moveTo(p.sx, p.sy + 2);
  ctx.lineTo(p.sx, p.sy + 6);
  ctx.stroke();
}

function minimap(ctx: CanvasRenderingContext2D, sim: GameSim, w: number) {
  const mw = w < 700 ? 96 : 132;
  const mh = w < 700 ? 72 : 98;
  const ox = w - mw - 12;
  const oy = 12;
  ctx.fillStyle = "rgba(20,18,15,0.78)";
  ctx.fillRect(ox, oy, mw, mh);
  ctx.strokeStyle = "#3a342c";
  ctx.strokeRect(ox + 0.5, oy + 0.5, mw - 1, mh - 1);
  const sx = (x: number) => ox + (x / 2000) * mw;
  const sy = (y: number) => oy + (y / 1500) * mh;
  ctx.fillStyle = "#143f46";
  ctx.fillRect(sx(0), sy(1320), mw, (180 / 1500) * mh);
  ctx.fillStyle = "#2c2a26";
  for (const road of ROADS) ctx.fillRect(sx(road.x), sy(road.y), (road.w / 2000) * mw, (road.h / 1500) * mh);
  const mark = sim.marker();
  if (mark) {
    ctx.fillStyle = "#f0c36a";
    ctx.fillRect(sx(mark.x) - 2, sy(mark.y) - 2, 4, 4);
  }
  ctx.fillStyle = "#e25b2a";
  ctx.beginPath();
  ctx.arc(sx(sim.player.x), sy(sim.player.y), 3, 0, Math.PI * 2);
  ctx.fill();
}
