import { inRect, rectsOverlap, type Rect } from "@/game/math";

export type VehKind = "compact" | "sedan" | "taxi" | "bus" | "truck" | "tankS" | "tankL" | "boat";
export type Gun = "mg" | "cannon" | "none";

export type VehSpec = {
  name: string;
  seats: number;
  radius: number;
  accel: number;
  max: number;
  turn: number;
  crush: number;
  hp: number;
  color: string;
  length: number;
  width: number;
  height: number;
  fuelUse: number;
  gun: Gun;
};

export const VEH: Record<VehKind, VehSpec> = {
  compact: {
    name: "Klíč",
    seats: 2,
    radius: 16,
    accel: 460,
    max: 370,
    turn: 2.5,
    crush: 1,
    hp: 80,
    color: "#f4efe4",
    length: 36,
    width: 18,
    height: 14,
    fuelUse: 3.2,
    gun: "mg",
  },
  sedan: {
    name: "Dálka",
    seats: 4,
    radius: 18,
    accel: 340,
    max: 310,
    turn: 2.2,
    crush: 1,
    hp: 120,
    color: "#e25b2a",
    length: 44,
    width: 20,
    height: 16,
    fuelUse: 3.5,
    gun: "mg",
  },
  taxi: {
    name: "Štafeta",
    seats: 4,
    radius: 18,
    accel: 320,
    max: 290,
    turn: 2.15,
    crush: 1,
    hp: 110,
    color: "#f0c36a",
    length: 44,
    width: 20,
    height: 16,
    fuelUse: 3.4,
    gun: "mg",
  },
  bus: {
    name: "Koráb",
    seats: 8,
    radius: 28,
    accel: 170,
    max: 175,
    turn: 1.15,
    crush: 2,
    hp: 240,
    color: "#2f6f74",
    length: 74,
    width: 26,
    height: 30,
    fuelUse: 5.2,
    gun: "mg",
  },
  truck: {
    name: "Valník",
    seats: 2,
    radius: 26,
    accel: 155,
    max: 165,
    turn: 1.2,
    crush: 2,
    hp: 220,
    color: "#6b5344",
    length: 64,
    width: 24,
    height: 26,
    fuelUse: 5,
    gun: "mg",
  },
  tankS: {
    name: "Mravenec",
    seats: 2,
    radius: 22,
    accel: 150,
    max: 150,
    turn: 1.4,
    crush: 3,
    hp: 340,
    color: "#3d4a32",
    length: 42,
    width: 28,
    height: 18,
    fuelUse: 6.5,
    gun: "cannon",
  },
  tankL: {
    name: "Ocel",
    seats: 2,
    radius: 32,
    accel: 100,
    max: 115,
    turn: 0.9,
    crush: 4,
    hp: 560,
    color: "#2c3328",
    length: 60,
    width: 36,
    height: 26,
    fuelUse: 8,
    gun: "cannon",
  },
  boat: {
    name: "Prám",
    seats: 6,
    radius: 30,
    accel: 240,
    max: 250,
    turn: 1.55,
    crush: 0,
    hp: 180,
    color: "#8a5a3a",
    length: 82,
    width: 30,
    height: 14,
    fuelUse: 4,
    gun: "none",
  },
};

export const ROADS: Rect[] = [
  { x: 40, y: 220, w: 1920, h: 100 },
  { x: 40, y: 620, w: 1920, h: 100 },
  { x: 40, y: 1020, w: 1920, h: 100 },
  { x: 40, y: 1180, w: 1920, h: 80 },
  { x: 260, y: 40, w: 100, h: 1240 },
  { x: 760, y: 40, w: 100, h: 1240 },
  { x: 1260, y: 40, w: 100, h: 1240 },
  { x: 1680, y: 40, w: 100, h: 1240 },
];

export const BLOCKS: Rect[] = [
  { x: 40, y: 40, w: 180, h: 140 },
  { x: 400, y: 40, w: 320, h: 140 },
  { x: 900, y: 40, w: 320, h: 140 },
  { x: 1400, y: 40, w: 240, h: 140 },
  { x: 40, y: 360, w: 180, h: 220 },
  { x: 400, y: 360, w: 320, h: 220 },
  { x: 900, y: 360, w: 320, h: 220 },
  { x: 1400, y: 360, w: 240, h: 220 },
  { x: 40, y: 760, w: 180, h: 220 },
  { x: 400, y: 760, w: 320, h: 220 },
  { x: 900, y: 760, w: 320, h: 220 },
  { x: 1400, y: 760, w: 240, h: 220 },
];

export const PIER: Rect = { x: 640, y: 1260, w: 140, h: 180 };
export const WATER: Rect = { x: 0, y: 1320, w: 2000, h: 180 };
export const MAP = { w: 2000, h: 1500 };

export type Building = Rect & { z: number; tone: number };

function mulberry32(seed: number) {
  let a = seed;
  return () => {
    a |= 0;
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export function makeBuildings(): Building[] {
  const rand = mulberry32(19);
  const out: Building[] = [];
  for (const b of BLOCKS) {
    const cols = b.w > 250 ? 2 : 1;
    const rows = b.h > 180 ? 2 : 1;
    const gap = 20;
    const cw = (b.w - gap * (cols + 1)) / cols;
    const ch = (b.h - gap * (rows + 1)) / rows;
    for (let r = 0; r < rows; r++) {
      for (let c = 0; c < cols; c++) {
        const shrinkW = 0.78 + rand() * 0.16;
        const shrinkH = 0.78 + rand() * 0.16;
        const w = cw * shrinkW;
        const h = ch * shrinkH;
        const x = b.x + gap + c * (cw + gap) + (cw - w) * 0.5;
        const y = b.y + gap + r * (ch + gap) + (ch - h) * 0.5;
        const z = 46 + rand() * 150;
        out.push({ x, y, w, h, z, tone: Math.floor(rand() * 4) });
      }
    }
  }
  return out;
}

export const BUILDINGS = makeBuildings();

export type PlaceKind = "gas" | "garage" | "shop" | "crew" | "dispatch";

export type Place = { id: PlaceKind; name: string; x: number; y: number };

export const PLACES: Place[] = [
  { id: "gas", name: "Benzín", x: 380, y: 340 },
  { id: "dispatch", name: "Dispečink", x: 740, y: 340 },
  { id: "crew", name: "Bar Posádka", x: 1240, y: 340 },
  { id: "shop", name: "Bistro Hlad", x: 380, y: 740 },
  { id: "garage", name: "Dílna", x: 740, y: 740 },
];

export type Spawn = { kind: VehKind; x: number; y: number; yaw: number; fuel: number; dirt: number };

const FACE_X = (5 * Math.PI) / 4;

export const SPAWNS: Spawn[] = [
  { kind: "sedan", x: 520, y: 270, yaw: FACE_X, fuel: 86, dirt: 8 },
  { kind: "compact", x: 1040, y: 270, yaw: FACE_X, fuel: 70, dirt: 4 },
  { kind: "taxi", x: 520, y: 670, yaw: FACE_X, fuel: 64, dirt: 18 },
  { kind: "bus", x: 1120, y: 670, yaw: FACE_X, fuel: 55, dirt: 22 },
  { kind: "truck", x: 1500, y: 670, yaw: FACE_X, fuel: 60, dirt: 30 },
  { kind: "tankS", x: 1730, y: 480, yaw: (3 * Math.PI) / 4, fuel: 72, dirt: 6 },
  { kind: "tankL", x: 1730, y: 900, yaw: (3 * Math.PI) / 4, fuel: 68, dirt: 12 },
  { kind: "boat", x: 980, y: 1410, yaw: FACE_X, fuel: 80, dirt: 0 },
];

export const WEAPONS = [
  { id: "pistol", name: "Pistole", rate: 4.2, dmg: 18, speed: 820, spread: 0.03, ammo: 72 },
  { id: "smg", name: "Samopal", rate: 12, dmg: 8, speed: 760, spread: 0.14, ammo: 180 },
  { id: "nade", name: "Granát", rate: 0.85, dmg: 78, speed: 240, spread: 0.04, ammo: 6 },
  { id: "rocket", name: "Raketomet", rate: 0.55, dmg: 120, speed: 430, spread: 0.02, ammo: 4 },
  { id: "flame", name: "Plamenomet", rate: 16, dmg: 7, speed: 280, spread: 0.22, ammo: 140 },
] as const;

export type WeaponId = (typeof WEAPONS)[number]["id"];

export const PRICE = {
  food: 20,
  armor: 45,
  ammo: 35,
  wash: 12,
  recruit: 80,
  outfit: 25,
};

export function onRoad(x: number, y: number): boolean {
  return ROADS.some((r) => inRect(x, y, r));
}

export function onPier(x: number, y: number): boolean {
  return inRect(x, y, PIER);
}

export function inWater(x: number, y: number): boolean {
  return inRect(x, y, WATER) && !onPier(x, y);
}

export function buildingAt(x: number, y: number): Building | null {
  for (const b of BUILDINGS) {
    if (inRect(x, y, b)) return b;
  }
  return null;
}

export function assertCity(): void {
  for (const b of BUILDINGS) {
    for (const r of ROADS) {
      if (rectsOverlap(b, r)) {
        throw new Error(`budova v silnici ${b.x.toFixed(0)},${b.y.toFixed(0)}`);
      }
    }
    if (rectsOverlap(b, WATER) || rectsOverlap(b, PIER)) {
      throw new Error("budova ve vodě");
    }
  }
  for (const p of PLACES) {
    if (onRoad(p.x, p.y) || buildingAt(p.x, p.y) || inWater(p.x, p.y)) {
      throw new Error(`místo ${p.id} není na chodníku`);
    }
  }
  for (const s of SPAWNS) {
    if (s.kind === "boat") {
      if (!inWater(s.x, s.y)) throw new Error("loď není ve vodě");
    } else if (!onRoad(s.x, s.y)) {
      throw new Error(`${s.kind} není na silnici`);
    }
  }
}
