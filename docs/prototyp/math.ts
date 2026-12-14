export type Vec = { x: number; y: number };

export const PX = 1.05;
export const PY = 0.56;
export const HZ = 0.92;

const A = Math.SQRT1_2;

/** Yaw 0 faces screen-up. Increasing yaw turns the nose left on screen. */
export function forwardFromYaw(yaw: number): Vec {
  const c = Math.cos(yaw);
  const s = Math.sin(yaw);
  const x0 = -A;
  const y0 = -A;
  return { x: x0 * c + y0 * s, y: -x0 * s + y0 * c };
}

export function yawFromDir(x: number, y: number): number {
  const len = Math.hypot(x, y) || 1;
  const nx = x / len;
  const ny = y / len;
  const s = (ny - nx) / Math.SQRT2;
  const c = -(nx + ny) / Math.SQRT2;
  return Math.atan2(s, c);
}

export function rightOf(f: Vec): Vec {
  return { x: -f.y, y: f.x };
}

export function leftOf(f: Vec): Vec {
  return { x: f.y, y: -f.x };
}

export function add(a: Vec, b: Vec): Vec {
  return { x: a.x + b.x, y: a.y + b.y };
}

export function mul(a: Vec, s: number): Vec {
  return { x: a.x * s, y: a.y * s };
}

export function norm(x: number, y: number): Vec {
  const l = Math.hypot(x, y);
  if (l < 1e-6) return { x: 0, y: 0 };
  return { x: x / l, y: y / l };
}

export function clamp(v: number, a: number, b: number): number {
  return Math.max(a, Math.min(b, v));
}

export function screenDirToWorld(sx: number, sy: number): Vec {
  const sr = { x: A, y: -A };
  const su = { x: -A, y: -A };
  return norm(sr.x * sx + su.x * sy, sr.y * sx + su.y * sy);
}

export type Rect = { x: number; y: number; w: number; h: number };

export function inRect(px: number, py: number, r: Rect): boolean {
  return px >= r.x && py >= r.y && px <= r.x + r.w && py <= r.y + r.h;
}

export function rectsOverlap(a: Rect, b: Rect): boolean {
  return a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y;
}

export function resolveCircleRect(
  x: number,
  y: number,
  rad: number,
  rect: Rect,
): { x: number; y: number; hit: boolean } {
  const cx = clamp(x, rect.x, rect.x + rect.w);
  const cy = clamp(y, rect.y, rect.y + rect.h);
  let dx = x - cx;
  let dy = y - cy;
  const d2 = dx * dx + dy * dy;
  if (d2 >= rad * rad) return { x, y, hit: false };
  if (d2 < 1e-8) {
    const left = x - rect.x;
    const right = rect.x + rect.w - x;
    const top = y - rect.y;
    const bot = rect.y + rect.h - y;
    const m = Math.min(left, right, top, bot);
    if (m === left) return { x: rect.x - rad, y, hit: true };
    if (m === right) return { x: rect.x + rect.w + rad, y, hit: true };
    if (m === top) return { x, y: rect.y - rad, hit: true };
    return { x, y: rect.y + rect.h + rad, hit: true };
  }
  const d = Math.sqrt(d2);
  const push = rad - d;
  return { x: x + (dx / d) * push, y: y + (dy / d) * push, hit: true };
}

export type Cam = {
  x: number;
  y: number;
  zoom: number;
  hw: number;
  hh: number;
  shakeX: number;
  shakeY: number;
};

export function project(x: number, y: number, z: number, cam: Cam): { sx: number; sy: number } {
  const rx = x - cam.x;
  const ry = y - cam.y;
  return {
    sx: (rx - ry) * PX * cam.zoom + cam.hw + cam.shakeX,
    sy: (rx + ry) * PY * cam.zoom - z * HZ * cam.zoom + cam.hh + cam.shakeY,
  };
}

export function screenToWorld(sx: number, sy: number, cam: Cam): Vec {
  const a = (sx - cam.hw - cam.shakeX) / (PX * cam.zoom) + cam.x - cam.y;
  const b = (sy - cam.hh - cam.shakeY) / (PY * cam.zoom) + cam.x + cam.y;
  return { x: (a + b) / 2, y: (b - a) / 2 };
}
