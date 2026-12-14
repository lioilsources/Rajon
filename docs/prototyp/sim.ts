import { Sfx } from "@/game/audio";
import {
  BUILDINGS,
  PLACES,
  PRICE,
  SPAWNS,
  VEH,
  WEAPONS,
  assertCity,
  buildingAt,
  inWater,
  onPier,
  onRoad,
  type PlaceKind,
  type VehKind,
} from "@/game/data";
import {
  clamp,
  forwardFromYaw,
  norm,
  resolveCircleRect,
  rightOf,
  screenDirToWorld,
  screenToWorld,
  yawFromDir,
  type Cam,
} from "@/game/math";

export type Panel = "none" | "shop" | "garage" | "gas" | "missions" | "crew" | "pause";

export type MissionKind = "taxi" | "deliver" | "hit" | "protect" | "bomb";

type Mission =
  | { kind: "taxi"; stage: "pick" | "ride"; fare: number; px: number; py: number; dx: number; dy: number }
  | { kind: "deliver"; stage: "get" | "drop"; ax: number; ay: number; bx: number; by: number }
  | { kind: "hit"; target: number }
  | { kind: "protect"; vip: number; left: number; wave: number }
  | { kind: "bomb"; stage: "go" | "run"; x: number; y: number; fuse: number };

export type ActorKind = "civil" | "hostile" | "crew" | "fare" | "vip";

export type Actor = {
  id: number;
  kind: ActorKind;
  name: string;
  x: number;
  y: number;
  hp: number;
  maxHp: number;
  yaw: number;
  r: number;
  cool: number;
  flash: number;
  dead: boolean;
  deadTtl: number;
  vehicleId: number | null;
  waypoints: { x: number; y: number }[];
  wp: number;
  flee: number;
};

export type Vehicle = {
  id: number;
  kind: VehKind;
  x: number;
  y: number;
  yaw: number;
  turret: number;
  speed: number;
  fuel: number;
  dirt: number;
  hp: number;
  color: string;
  alive: boolean;
  passengers: number[];
  cool: number;
};

type ShotKind = "bullet" | "rocket" | "nade" | "flame" | "shell" | "mine";

type Shot = {
  on: boolean;
  kind: ShotKind;
  x: number;
  y: number;
  z: number;
  vx: number;
  vy: number;
  vz: number;
  ttl: number;
  dmg: number;
  rad: number;
  team: "player" | "enemy";
  fuse: number;
  arm: number;
  ignore: number;
};

export type Particle = {
  on: boolean;
  x: number;
  y: number;
  z: number;
  vx: number;
  vy: number;
  vz: number;
  ttl: number;
  max: number;
  color: string;
  size: number;
};

export type Floater = { x: number; y: number; text: string; ttl: number };

export type UiSnap = {
  playing: boolean;
  hp: number;
  armor: number;
  cash: number;
  weapon: string;
  ammo: number;
  weaponIndex: number;
  vehicle: string | null;
  vehKind: VehKind | null;
  fuel: number;
  dirt: number;
  vhp: number;
  vmax: number;
  speed: number;
  boat: boolean;
  onDeck: boolean;
  objective: string;
  prompt: string | null;
  panel: Panel;
  toast: string;
  crew: number;
  aboard: number;
  seats: number;
  outfit: number;
  hasSave: boolean;
  plant: number;
  mission: MissionKind | null;
};

const SAVE_KEY = "rajon-v1";

declare global {
  interface Window {
    __controlsTest?: {
      getYaw: () => number;
      getSpeed: () => number;
      setKeys?: (codes: string[]) => void;
      setSteer?: (v: number) => void;
    };
  }
}

const CREW_NAMES = ["Mára", "Lída", "Štěp"];

type Input = {
  keys: Set<string>;
  probe: Set<string> | null;
  steerOverride: number | null;
  moveX: number;
  moveY: number;
  aimX: number;
  aimY: number;
  aiming: boolean;
  fireHeld: boolean;
  interactHeld: boolean;
  enterHeld: boolean;
  mineHeld: boolean;
  cycleHeld: boolean;
  dropHeld: boolean;
  deckHeld: boolean;
  mouseX: number;
  mouseY: number;
  mouseValid: boolean;
  mouseDown: boolean;
};

function emptyInput(): Input {
  return {
    keys: new Set(),
    probe: null,
    steerOverride: null,
    moveX: 0,
    moveY: 0,
    aimX: 0,
    aimY: 0,
    aiming: false,
    fireHeld: false,
    interactHeld: false,
    enterHeld: false,
    mineHeld: false,
    cycleHeld: false,
    dropHeld: false,
    deckHeld: false,
    mouseX: 0,
    mouseY: 0,
    mouseValid: false,
    mouseDown: false,
  };
}

export class GameSim {
  playing = false;
  time = 0;
  panel: Panel = "none";
  toast = "";
  toastTtl = 0;
  cash = 140;
  outfit = 0;
  weapon = 0;
  ammo: number[] = WEAPONS.map((w) => w.ammo);
  plant = 0;
  shake = 0;
  rev = 1;
  viewW = 1280;
  viewH = 720;
  reduceMotion = false;
  camX = 520;
  camY = 270;
  actors: Actor[] = [];
  vehicles: Vehicle[] = [];
  shots: Shot[] = [];
  particles: Particle[] = [];
  floaters: Floater[] = [];
  readonly input = emptyInput();
  readonly sfx = new Sfx();
  player = {
    x: 520,
    y: 270,
    hp: 100,
    armor: 20,
    yaw: (5 * Math.PI) / 4,
    r: 12,
    vehicleId: 0 as number | null,
    onDeck: false,
    deckX: 0,
    deckY: 0,
    invuln: 0,
    flash: 0,
  };

  private mission: Mission | null = null;
  private uid = 1;
  private uiAcc = 0;
  private saveAcc = 0;
  private hostileAcc = 8;
  private prev = {
    interact: false,
    enter: false,
    mine: false,
    cycle: false,
    drop: false,
    deck: false,
  };
  private lowFuelSaid = false;

  constructor() {
    assertCity();
    for (let i = 0; i < 96; i++) this.shots.push(this.blankShot());
    for (let i = 0; i < 160; i++) {
      this.particles.push({
        on: false, x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0, ttl: 0, max: 1, color: "#fff", size: 2,
      });
    }
    this.vehicles = SPAWNS.map((s, id) => ({
      id,
      kind: s.kind,
      x: s.x,
      y: s.y,
      yaw: s.yaw,
      turret: s.yaw,
      speed: 0,
      fuel: s.fuel,
      dirt: s.dirt,
      hp: VEH[s.kind].hp,
      color: VEH[s.kind].color,
      alive: true,
      passengers: [],
      cool: 0,
    }));
    this.syncRider();
    this.seedPeople();
    this.attachProbe();
  }

  private attachProbe() {
    window.__controlsTest = {
      getYaw: () => this.driven()?.yaw ?? this.player.yaw,
      getSpeed: () => this.driven()?.speed ?? 0,
      setKeys: (codes: string[]) => {
        this.input.probe = new Set(codes);
      },
      setSteer: (v: number) => {
        this.input.steerOverride = v;
      },
    };
  }

  private nid() {
    this.uid += 1;
    return this.uid;
  }

  private blankShot(): Shot {
    return {
      on: false, kind: "bullet", x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0,
      ttl: 0, dmg: 0, rad: 4, team: "player", fuse: 0, arm: 0, ignore: -1,
    };
  }

  startNew() {
    this.sfx.unlock();
    this.playing = true;
    this.panel = "none";
    this.mission = null;
    this.player.vehicleId = this.vehicles[0]?.alive ? 0 : null;
    this.player.onDeck = false;
    this.player.hp = Math.max(this.player.hp, 40);
    this.syncRider();
    this.say("Dálka nastartovaná. Dispečink je o blok dál.");
    this.rev++;
  }

  private say(text: string) {
    this.toast = text;
    this.toastTtl = 3.2;
    this.rev++;
  }

  private isDown(code: string) {
    return (this.input.probe ?? this.input.keys).has(code);
  }

  private probing() {
    return this.input.probe != null;
  }

  openPanel(panel: Panel) {
    if (!this.playing) return;
    this.panel = panel;
    this.rev++;
  }

  closePanel() {
    this.panel = "none";
    this.rev++;
  }

  togglePause() {
    if (!this.playing) return;
    this.panel = this.panel === "pause" ? "none" : "pause";
    this.rev++;
  }

  private playerPos(): { x: number; y: number } {
    return { x: this.player.x, y: this.player.y };
  }

  driven(): Vehicle | null {
    if (this.player.vehicleId == null) return null;
    const v = this.vehicles[this.player.vehicleId];
    if (!v || !v.alive) return null;
    return v;
  }

  private spec(v: Vehicle) {
    return VEH[v.kind];
  }

  snapshot(): UiSnap {
    const v = this.driven();
    const spec = v ? this.spec(v) : null;
    const w = WEAPONS[this.weapon] ?? WEAPONS[0];
    const aboard = v ? v.passengers.length : 0;
    return {
      playing: this.playing,
      hp: this.player.hp,
      armor: this.player.armor,
      cash: this.cash,
      weapon: v && v.kind !== "boat" ? (spec?.gun === "cannon" ? "Kanón" : "Kulomet") : w.name,
      ammo: v && v.kind !== "boat" ? -1 : (this.ammo[this.weapon] ?? 0),
      weaponIndex: this.weapon,
      vehicle: spec?.name ?? null,
      vehKind: v?.kind ?? null,
      fuel: v?.fuel ?? 0,
      dirt: v?.dirt ?? 0,
      vhp: v?.hp ?? 0,
      vmax: spec?.hp ?? 1,
      speed: v ? Math.abs(v.speed) : 0,
      boat: v?.kind === "boat",
      onDeck: this.player.onDeck,
      objective: this.objective(),
      prompt: this.prompt(),
      panel: this.panel,
      toast: this.toastTtl > 0 ? this.toast : "",
      crew: this.livingCrew(),
      aboard,
      seats: spec?.seats ?? 0,
      outfit: this.outfit,
      hasSave: this.peekSave(),
      plant: this.plant,
      mission: this.mission?.kind ?? null,
    };
  }

  private peekSave() {
    try {
      return localStorage.getItem(SAVE_KEY) != null;
    } catch {
      return false;
    }
  }

  private objective(): string {
    const m = this.mission;
    if (!m) return "Dispečink vydává zakázky. Taxík, zásilka, zásah, ochrana, nálož.";
    if (m.kind === "taxi" && m.stage === "pick") {
      return this.driven()?.kind === "taxi" ? "Host čeká na značce." : "Nasedni do Štafety a vyzvedni hosta.";
    }
    if (m.kind === "taxi") return "Dovez hosta na značku.";
    if (m.kind === "deliver" && m.stage === "get") return "Seber balík. Podrž Čin u značky.";
    if (m.kind === "deliver") return "Dovez balík na značku a použij Čin.";
    if (m.kind === "hit") return "Zastav označeného člověka. Značka ho drží.";
    if (m.kind === "protect") return `Braň klienta. Zbývá ${Math.ceil(m.left)} s.`;
    if (m.kind === "bomb" && m.stage === "go") return "Drž Čin u značky a polož nálož.";
    if (m.kind === "bomb") return `Utíkej od nálože. Výbuch za ${Math.ceil(m.fuse)} s.`;
    return "";
  }

  private prompt(): string | null {
    if (this.panel !== "none" || !this.playing) return null;
    const m = this.mission;
    const p = this.playerPos();
    if (m?.kind === "bomb" && m.stage === "go" && Math.hypot(p.x - m.x, p.y - m.y) < 48) {
      return "Drž Čin — kladeš nálož";
    }
    if (m?.kind === "deliver" && Math.hypot(p.x - (m.stage === "get" ? m.ax : m.bx), p.y - (m.stage === "get" ? m.ay : m.by)) < 48) {
      return m.stage === "get" ? "Čin — sebrat balík" : "Čin — předat balík";
    }
    const place = this.nearPlace();
    if (place) return `${place.name} — Čin`;
    return null;
  }

  marker(): { x: number; y: number } | null {
    const m = this.mission;
    if (!m) return null;
    if (m.kind === "taxi") return m.stage === "pick" ? { x: m.px, y: m.py } : { x: m.dx, y: m.dy };
    if (m.kind === "deliver") return m.stage === "get" ? { x: m.ax, y: m.ay } : { x: m.bx, y: m.by };
    if (m.kind === "hit") {
      const t = this.actors.find((a) => a.id === m.target && !a.dead);
      return t ? { x: t.x, y: t.y } : null;
    }
    if (m.kind === "protect") {
      const t = this.actors.find((a) => a.id === m.vip && !a.dead);
      return t ? { x: t.x, y: t.y } : null;
    }
    if (m.kind === "bomb") return { x: m.x, y: m.y };
    return null;
  }

  camera(): Cam {
    const zoom = clamp(Math.min(this.viewW, this.viewH * 1.3) / 780, 0.78, 1.42);
    return {
      x: this.camX,
      y: this.camY,
      zoom,
      hw: this.viewW / 2,
      hh: this.viewH / 2,
      shakeX: 0,
      shakeY: 0,
    };
  }

  pointer(sx: number, sy: number, down: boolean) {
    const cam = this.camera();
    const p = screenToWorld(sx, sy, cam);
    this.input.mouseX = p.x;
    this.input.mouseY = p.y;
    this.input.mouseValid = true;
    this.input.mouseDown = down;
  }

  step(dt: number) {
    this.time += dt;
    if (this.toastTtl > 0) {
      this.toastTtl -= dt;
      if (this.toastTtl <= 0) this.rev++;
    }
    if (!this.playing || this.panel !== "none") {
      this.sfx.engine(0);
      this.decayCosmetic(dt);
      return;
    }
    this.readEdges();
    this.handleMenus();
    this.drive(dt);
    this.updateShots(dt);
    this.updateActors(dt);
    this.updateMission(dt);
    this.decayCosmetic(dt);
    this.syncRider();
    this.updateCamera(dt);
    const v = this.driven();
    const moving = v && !this.player.onDeck ? Math.min(1, Math.abs(v.speed) / 280) : 0;
    this.sfx.engine(moving * (v && v.fuel > 0 ? 1 : 0));
    this.uiAcc += dt;
    this.saveAcc += dt;
    if (this.uiAcc > 0.12) {
      this.uiAcc = 0;
      this.rev++;
    }
    if (this.saveAcc > 6) {
      this.saveAcc = 0;
      this.save();
    }
  }

  private decayCosmetic(dt: number) {
    this.shake = Math.max(0, this.shake - dt * 18);
    this.player.flash = Math.max(0, this.player.flash - dt);
    this.player.invuln = Math.max(0, this.player.invuln - dt);
    for (const p of this.particles) {
      if (!p.on) continue;
      p.ttl -= dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.z = Math.max(0, p.z + p.vz * dt);
      p.vz -= 280 * dt;
      if (p.ttl <= 0) p.on = false;
    }
    for (const f of this.floaters) f.ttl -= dt;
    if (this.floaters.length > 14) this.floaters.splice(0, this.floaters.length - 14);
    this.floaters = this.floaters.filter((f) => f.ttl > 0);
  }

  private readEdges() {
    const interact = this.isDown("KeyF") || this.input.interactHeld;
    const enter = this.isDown("KeyE") || this.input.enterHeld;
    const mine = this.isDown("KeyG") || this.input.mineHeld;
    const cycle = this.isDown("KeyQ") || this.input.cycleHeld;
    const drop = this.isDown("KeyX") || this.input.dropHeld;
    const deck = this.isDown("KeyR") || this.input.deckHeld;
    const edge = {
      interact: interact && !this.prev.interact,
      enter: enter && !this.prev.enter,
      mine: mine && !this.prev.mine,
      cycle: cycle && !this.prev.cycle,
      drop: drop && !this.prev.drop,
      deck: deck && !this.prev.deck,
    };
    this.prev = { interact, enter, mine, cycle, drop, deck };
    if (edge.enter) this.toggleVehicle();
    if (edge.deck) this.toggleDeck();
    if (edge.drop) this.dropCrew();
    if (edge.cycle) this.weapon = (this.weapon + 1) % WEAPONS.length;
    if (edge.mine) this.dropMine();
    for (let i = 0; i < WEAPONS.length; i++) {
      if (this.isDown(`Digit${i + 1}`)) this.weapon = i;
    }
    if (edge.interact) this.tryInteract();
    const hold = interact;
    if (this.mission?.kind === "bomb" && this.mission.stage === "go" && hold && this.nearBomb()) {
      this.plant = Math.min(1.6, this.plant + 1 / 60);
    } else if (!(this.mission?.kind === "bomb" && this.mission.stage === "go" && this.nearBomb())) {
      this.plant = Math.max(0, this.plant - 0.05);
    }
  }

  private handleMenus() {
    if (this.plant >= 1.6 && this.mission?.kind === "bomb" && this.mission.stage === "go") {
      this.mission.stage = "run";
      this.mission.fuse = 6;
      this.plant = 0;
      this.say("Nálož tiká. Zmiz.");
      this.sfx.gun("heavy");
    }
  }

  private nearBomb() {
    const m = this.mission;
    if (m?.kind !== "bomb") return false;
    const p = this.playerPos();
    return Math.hypot(p.x - m.x, p.y - m.y) < 48;
  }

  private nearPlace() {
    const p = this.playerPos();
    let best: (typeof PLACES)[number] | null = null;
    let bestD = 58;
    for (const place of PLACES) {
      const d = Math.hypot(place.x - p.x, place.y - p.y);
      if (d < bestD) {
        best = place;
        bestD = d;
      }
    }
    return best;
  }

  private tryInteract() {
    const m = this.mission;
    const p = this.playerPos();
    if (m?.kind === "deliver") {
      const tx = m.stage === "get" ? m.ax : m.bx;
      const ty = m.stage === "get" ? m.ay : m.by;
      if (Math.hypot(p.x - tx, p.y - ty) < 48) {
        if (m.stage === "get") {
          m.stage = "drop";
          this.say("Balík je u tebe.");
        } else {
          this.cash += 180;
          this.floater(p.x, p.y, "+180");
          this.sfx.cash();
          this.mission = null;
          this.say("Zásilka předaná.");
        }
        return;
      }
    }
    if (m?.kind === "bomb" && m.stage === "go" && this.nearBomb()) return;
    const place = this.nearPlace();
    if (!place) return;
    const map: Record<PlaceKind, Panel> = {
      gas: "gas",
      garage: "garage",
      shop: "shop",
      crew: "crew",
      dispatch: "missions",
    };
    this.openPanel(map[place.id]);
  }

  private footDir() {
    let sx = 0;
    let sy = 0;
    if (!this.probing()) {
      sx += this.input.moveX;
      sy += this.input.moveY;
    }
    if (this.isDown("KeyA") || this.isDown("ArrowLeft")) sx -= 1;
    if (this.isDown("KeyD") || this.isDown("ArrowRight")) sx += 1;
    if (this.isDown("KeyW") || this.isDown("ArrowUp")) sy += 1;
    if (this.isDown("KeyS") || this.isDown("ArrowDown")) sy -= 1;
    if (sx === 0 && sy === 0) return { x: 0, y: 0 };
    return screenDirToWorld(sx, sy);
  }

  private aimDir(originX: number, originY: number) {
    if (!this.probing() && this.input.aiming && Math.hypot(this.input.aimX, this.input.aimY) > 0.25) {
      return screenDirToWorld(this.input.aimX, this.input.aimY);
    }
    if (this.input.mouseValid) {
      return norm(this.input.mouseX - originX, this.input.mouseY - originY);
    }
    return forwardFromYaw(this.player.yaw);
  }

  private drive(dt: number) {
    const v = this.driven();
    const firing = this.wantsFire();
    if (!v) {
      const d = this.footDir();
      const speed = 148;
      if (d.x || d.y) {
        const next = this.pushLand(this.player.x + d.x * speed * dt, this.player.y + d.y * speed * dt, this.player.r);
        this.player.x = next.x;
        this.player.y = next.y;
      }
      const aim = this.aimDir(this.player.x, this.player.y);
      if (aim.x || aim.y) this.player.yaw = yawFromDir(aim.x, aim.y);
      if (firing) this.firePersonal(aim);
      this.tryBoardNearby(dt);
      return;
    }
    const spec = this.spec(v);
    if (v.kind === "boat" && this.player.onDeck) {
      this.coastBoat(v, dt);
      const d = this.footDir();
      const f = forwardFromYaw(v.yaw);
      const r = rightOf(f);
      const localR = d.x * r.x + d.y * r.y;
      const localF = d.x * f.x + d.y * f.y;
      this.player.deckX = clamp(this.player.deckX + localR * 110 * dt, -spec.width * 0.32, spec.width * 0.32);
      this.player.deckY = clamp(this.player.deckY + localF * 110 * dt, -spec.length * 0.34, spec.length * 0.28);
      this.syncRider();
      const aim = this.aimDir(this.player.x, this.player.y);
      if (aim.x || aim.y) this.player.yaw = yawFromDir(aim.x, aim.y);
      if (firing) this.firePersonal(aim);
      return;
    }
    let steer = 0;
    let throttle = 0;
    if (this.isDown("KeyA") || this.isDown("ArrowLeft")) steer += 1;
    if (this.isDown("KeyD") || this.isDown("ArrowRight")) steer -= 1;
    if (this.isDown("KeyW") || this.isDown("ArrowUp")) throttle += 1;
    if (this.isDown("KeyS") || this.isDown("ArrowDown")) throttle -= 1;
    if (!this.probing()) {
      steer -= this.input.moveX;
      throttle += this.input.moveY;
    }
    if (this.input.steerOverride != null) steer = this.input.steerOverride;
    steer = clamp(steer, -1, 1);
    throttle = clamp(throttle, -1, 1);
    if (v.fuel <= 0 && throttle > 0) {
      throttle = 0;
      if (!this.lowFuelSaid) {
        this.lowFuelSaid = true;
        this.say("Prázdná nádrž.");
      }
    }
    const off = v.kind !== "boat" && !onRoad(v.x, v.y);
    const accel = spec.accel * (off && spec.crush < 3 ? 0.62 : 1);
    const max = spec.max * (off && spec.crush < 3 ? 0.5 : off ? 0.82 : 1);
    v.speed += throttle * accel * dt;
    v.speed -= v.speed * 1.15 * dt;
    v.speed = clamp(v.speed, -max * 0.42, max);
    const sf = clamp(Math.abs(v.speed) / 70, 0.42, 1);
    const reverse = v.speed >= -8 ? 1 : -1;
    v.yaw += steer * spec.turn * sf * reverse * dt;
    if (Math.abs(throttle) > 0.2 && Math.abs(v.speed) > 30) {
      v.fuel = Math.max(0, v.fuel - spec.fuelUse * dt * Math.abs(throttle));
      if (v.fuel > 2) this.lowFuelSaid = false;
    }
    if (off) v.dirt = Math.min(100, v.dirt + dt * 10);
    const f = forwardFromYaw(v.yaw);
    if (v.kind === "boat") this.coastMoveBoat(v, f, dt, true);
    else this.moveLandVehicle(v, f, dt);
    this.crushAndBump(v);
    if (v.hp <= 0) this.wreck(v);
    this.aimTurret(v, dt);
    if (firing && v.kind !== "boat") this.fireMounted(v);
    if (firing && v.kind === "boat") this.firePersonal(this.aimDir(v.x, v.y));
    this.tryBoardNearby(dt);
    for (const id of v.passengers) {
      const a = this.actors.find((x) => x.id === id);
      if (a && !a.dead) {
        a.x = v.x;
        a.y = v.y;
      }
    }
  }

  private coastBoat(v: Vehicle, dt: number) {
    v.speed *= Math.exp(-0.45 * dt);
    const f = forwardFromYaw(v.yaw);
    this.coastMoveBoat(v, f, dt, false);
  }

  private coastMoveBoat(v: Vehicle, f: { x: number; y: number }, dt: number, burn: boolean) {
    const nx = v.x + f.x * v.speed * dt;
    const ny = v.y + f.y * v.speed * dt;
    if (this.boatOk(nx, ny, this.spec(v).radius)) {
      v.x = nx;
      v.y = ny;
    } else if (burn) {
      v.speed *= 0.2;
    } else {
      v.speed *= 0.4;
    }
  }

  private boatOk(x: number, y: number, rad: number) {
    if (y - rad < 1342 || y + rad > 1486 || x - rad < 36 || x + rad > 1964) return false;
    const hit = resolveCircleRect(x, y, rad, { x: 640, y: 1260, w: 140, h: 180 });
    if (hit.hit) return false;
    return inWater(x, y);
  }

  private moveLandVehicle(v: Vehicle, f: { x: number; y: number }, dt: number) {
    const nx = v.x + f.x * v.speed * dt;
    const ny = v.y + f.y * v.speed * dt;
    const pushed = this.pushLand(nx, ny, this.spec(v).radius);
    if (pushed.hit && Math.abs(v.speed) > 70) {
      v.hp -= Math.abs(v.speed) * dt * 7;
      v.speed *= 0.42;
      v.dirt = Math.min(100, v.dirt + 1.5);
      this.shake = Math.min(10, this.shake + 3);
    }
    v.x = pushed.x;
    v.y = pushed.y;
  }

  private pushLand(x: number, y: number, rad: number) {
    let hit = false;
    for (let k = 0; k < 3; k++) {
      for (const b of BUILDINGS) {
        const r = resolveCircleRect(x, y, rad, b);
        if (r.hit) {
          x = r.x;
          y = r.y;
          hit = true;
        }
      }
    }
    if (x < 22 + rad) {
      x = 22 + rad;
      hit = true;
    }
    if (x > MAP_W - rad) {
      x = MAP_W - rad;
      hit = true;
    }
    if (y < 22 + rad) {
      y = 22 + rad;
      hit = true;
    }
    if (inWater(x, y)) {
      hit = true;
      if (x > 640 && x < 780) {
        x = clamp(x, 652, 768);
        y = Math.min(y, 1428);
        if (inWater(x, y)) y = 1302 - rad;
      } else {
        y = Math.min(y, 1302 - rad);
      }
    } else if (!onPier(x, y) && y > 1302 - rad) {
      y = 1302 - rad;
      hit = true;
    }
    return { x, y, hit };
  }

  private crushAndBump(self: Vehicle) {
    const ss = this.spec(self);
    for (const other of this.vehicles) {
      if (other === self || !other.alive || other.kind === "boat" || self.kind === "boat") continue;
      const os = this.spec(other);
      const dx = other.x - self.x;
      const dy = other.y - self.y;
      const dist = Math.hypot(dx, dy) || 0.001;
      const need = ss.radius + os.radius;
      if (dist >= need) continue;
      const can =
        (ss.crush >= 4 && os.crush >= 1 && os.crush <= 2) || (ss.crush === 3 && os.crush === 1);
      if (can && Math.abs(self.speed) > 55 && this.player.vehicleId === self.id) {
        this.wreck(other);
        self.dirt = Math.min(100, self.dirt + 6);
        continue;
      }
      const push = (need - dist) / 2;
      const nx = dx / dist;
      const ny = dy / dist;
      if (this.player.vehicleId !== other.id) {
        other.x += nx * push;
        other.y += ny * push;
      }
      if (this.player.vehicleId !== self.id) {
        self.x -= nx * push;
        self.y -= ny * push;
      } else {
        self.speed *= 0.92;
      }
    }
    if (Math.abs(self.speed) > 90 && this.player.vehicleId === self.id) {
      for (const a of this.actors) {
        if (a.dead || a.vehicleId != null || a.kind === "crew") continue;
        const d = Math.hypot(a.x - self.x, a.y - self.y);
        if (d < ss.radius + a.r) {
          this.hurtActor(a, ss.crush >= 3 ? 90 : 28, "player");
          const nx = (a.x - self.x) / (d || 1);
          const ny = (a.y - self.y) / (d || 1);
          a.x += nx * 18;
          a.y += ny * 18;
        }
      }
    }
  }

  private aimTurret(v: Vehicle, dt: number) {
    if (v.kind !== "tankS" && v.kind !== "tankL") {
      v.turret = v.yaw;
      return;
    }
    let target = v.yaw;
    if (this.input.mouseValid || this.input.aiming) {
      const aim = this.aimDir(v.x, v.y);
      if (aim.x || aim.y) target = yawFromDir(aim.x, aim.y);
    }
    const diff = Math.atan2(Math.sin(target - v.turret), Math.cos(target - v.turret));
    v.turret += clamp(diff, -2.4 * dt, 2.4 * dt);
  }

  private wantsFire() {
    if (this.probing() && !this.isDown("Space")) return this.input.mouseDown || this.input.fireHeld;
    return this.isDown("Space") || this.input.mouseDown || this.input.fireHeld || (this.input.aiming && Math.hypot(this.input.aimX, this.input.aimY) > 0.45);
  }

  private firePersonal(dir: { x: number; y: number }) {
    const w = WEAPONS[this.weapon];
    if (!w || (this.ammo[this.weapon] ?? 0) <= 0) return;
    if (this.player.flash < 0 && false) return;
    const cool = 1 / w.rate;
    if (this.playerCooldown > 0) return;
    this.playerCooldown = cool;
    this.ammo[this.weapon] = (this.ammo[this.weapon] ?? 0) - 1;
    const origin = this.playerPos();
    this.spawnWeapon(w.id, origin.x, origin.y, dir, "player", -1);
  }

  private playerCooldown = 0;

  private fireMounted(v: Vehicle) {
    const spec = this.spec(v);
    if (spec.gun === "none" || v.cool > 0) return;
    const cannon = spec.gun === "cannon";
    v.cool = cannon ? 0.95 : 0.08;
    const yaw = cannon ? v.turret : v.yaw;
    const f = forwardFromYaw(yaw);
    this.spawnShot({
      kind: cannon ? "shell" : "bullet",
      x: v.x + f.x * (spec.length * 0.45),
      y: v.y + f.y * (spec.length * 0.45),
      z: cannon ? 22 : 16,
      vx: f.x * (cannon ? 520 : 900),
      vy: f.y * (cannon ? 520 : 900),
      vz: 0,
      ttl: cannon ? 1.4 : 0.7,
      dmg: cannon ? 48 : 9,
      rad: cannon ? 8 : 4,
      team: "player",
      fuse: cannon ? 2 : 0,
      arm: 0,
      ignore: v.id,
    });
    this.sfx.gun(cannon ? "heavy" : "light");
    this.burst(v.x + f.x * 20, v.y + f.y * 20, cannon ? 20 : 14, "#f0c36a", 4);
    this.shake = Math.min(8, this.shake + (cannon ? 4 : 1.2));
  }

  private spawnWeapon(
    id: string,
    x: number,
    y: number,
    dir: { x: number; y: number },
    team: "player" | "enemy",
    ignore: number,
  ) {
    const w = WEAPONS.find((item) => item.id === id) ?? WEAPONS[0];
    const ang = Math.atan2(dir.y, dir.x) + (Math.random() - 0.5) * w.spread;
    const dx = Math.cos(ang);
    const dy = Math.sin(ang);
    if (w.id === "nade") {
      this.spawnShot({
        kind: "nade", x, y, z: 22, vx: dx * 210, vy: dy * 210, vz: 210,
        ttl: 2, dmg: w.dmg, rad: 6, team, fuse: 1.15, arm: 0.15, ignore,
      });
      this.sfx.gun("light");
      return;
    }
    if (w.id === "rocket") {
      this.spawnShot({
        kind: "rocket", x, y, z: 18, vx: dx * w.speed, vy: dy * w.speed, vz: 0,
        ttl: 1.6, dmg: w.dmg, rad: 7, team, fuse: 2, arm: 0.08, ignore,
      });
      this.sfx.gun("heavy");
      return;
    }
    if (w.id === "flame") {
      this.spawnShot({
        kind: "flame", x: x + dx * 14, y: y + dy * 14, z: 14, vx: dx * w.speed, vy: dy * w.speed, vz: 12,
        ttl: 0.28, dmg: w.dmg, rad: 12, team, fuse: 0, arm: 0, ignore,
      });
      this.sfx.gun("flame");
      return;
    }
    this.spawnShot({
      kind: "bullet", x: x + dx * 12, y: y + dy * 12, z: 16, vx: dx * w.speed, vy: dy * w.speed, vz: 0,
      ttl: 0.55, dmg: w.dmg, rad: 4, team, fuse: 0, arm: 0, ignore,
    });
    this.sfx.gun("light");
  }

  private spawnShot(partial: Omit<Shot, "on">) {
    const slot = this.shots.find((s) => !s.on);
    if (!slot) return;
    Object.assign(slot, partial, { on: true });
  }

  private dropMine() {
    const v = this.driven();
    if (!v || v.kind === "boat" || this.player.onDeck) return;
    const mines = this.shots.filter((s) => s.on && s.kind === "mine").length;
    if (mines >= 5) {
      this.say("Víc min se nevejde.");
      return;
    }
    const f = forwardFromYaw(v.yaw);
    const spec = this.spec(v);
    this.spawnShot({
      kind: "mine",
      x: v.x - f.x * (spec.length * 0.55),
      y: v.y - f.y * (spec.length * 0.55),
      z: 2,
      vx: 0,
      vy: 0,
      vz: 0,
      ttl: 24,
      dmg: 84,
      rad: 10,
      team: "player",
      fuse: 24,
      arm: 0.7,
      ignore: v.id,
    });
    this.say("Mina za tebou.");
  }

  private updateShots(dt: number) {
    this.playerCooldown = Math.max(0, this.playerCooldown - dt);
    for (const v of this.vehicles) v.cool = Math.max(0, v.cool - dt);
    for (const s of this.shots) {
      if (!s.on) continue;
      s.ttl -= dt;
      s.arm = Math.max(0, s.arm - dt);
      if (s.kind !== "mine") {
        s.x += s.vx * dt;
        s.y += s.vy * dt;
        s.z += s.vz * dt;
        if (s.kind === "nade") s.vz -= 420 * dt;
      }
      if (s.ttl <= 0) {
        if (s.kind === "nade" || s.kind === "rocket" || s.kind === "shell" || s.kind === "mine") this.explode(s);
        s.on = false;
        continue;
      }
      if (s.kind === "nade" && s.z <= 0) {
        s.z = 0;
        s.vz = 0;
        s.vx *= 0.5;
        s.vy *= 0.5;
      }
      s.fuse -= dt;
      if (s.kind === "nade" && s.fuse <= 0) {
        this.explode(s);
        s.on = false;
        continue;
      }
      if (s.kind === "bullet" || s.kind === "shell" || s.kind === "rocket" || s.kind === "flame") {
        if (s.z < 4 || buildingAt(s.x, s.y)) {
          if (s.kind === "bullet" || s.kind === "flame") {
            this.burst(s.x, s.y, s.z, "#f4efe4", 3);
            s.on = false;
          } else {
            this.explode(s);
            s.on = false;
          }
          continue;
        }
      }
      if (s.kind === "mine") {
        if (s.arm > 0) continue;
        if (this.mineTripped(s)) {
          this.explode(s);
          s.on = false;
        }
        continue;
      }
      this.shotHits(s);
    }
  }

  private mineTripped(s: Shot) {
    for (const v of this.vehicles) {
      if (!v.alive || v.id === s.ignore || v.kind === "boat") continue;
      if (Math.hypot(v.x - s.x, v.y - s.y) < this.spec(v).radius + 8) return true;
    }
    for (const a of this.actors) {
      if (a.dead || a.vehicleId != null) continue;
      if (Math.hypot(a.x - s.x, a.y - s.y) < a.r + 10) return true;
    }
    const p = this.playerPos();
    if (this.player.vehicleId == null && Math.hypot(p.x - s.x, p.y - s.y) < 18) return true;
    return false;
  }

  private shotHits(s: Shot) {
    if (s.arm > 0 && (s.kind === "rocket" || s.kind === "nade")) return;
    const p = this.playerPos();
    if (s.team === "enemy" && this.player.invuln <= 0) {
      const d = Math.hypot(p.x - s.x, p.y - s.y);
      const v = this.driven();
      if (v && d < this.spec(v).radius) {
        v.hp -= s.dmg * 0.45;
        this.shake = Math.min(8, this.shake + 2);
        s.on = false;
        if (v.hp <= 0) this.wreck(v);
        return;
      }
      if (!v && d < this.player.r + s.rad) {
        this.hurtPlayer(s.dmg);
        s.on = false;
        return;
      }
    }
    for (const a of this.actors) {
      if (a.dead || a.vehicleId != null) continue;
      if (s.team === "player" && (a.kind === "crew" || a.kind === "vip" || a.kind === "fare")) continue;
      if (s.team === "enemy" && a.kind === "hostile") continue;
      if (Math.hypot(a.x - s.x, a.y - s.y) < a.r + s.rad) {
        this.hurtActor(a, s.dmg, s.team);
        if (s.kind === "rocket" || s.kind === "shell") this.explode(s);
        s.on = false;
        return;
      }
    }
    if (s.team === "player") {
      for (const v of this.vehicles) {
        if (!v.alive || v.kind === "boat" || v.id === s.ignore || v.id === this.player.vehicleId) continue;
        if (Math.hypot(v.x - s.x, v.y - s.y) < this.spec(v).radius) {
          v.hp -= s.dmg;
          this.burst(s.x, s.y, 12, "#f0c36a", 4);
          if (s.kind !== "bullet" && s.kind !== "flame") this.explode(s);
          s.on = false;
          if (v.hp <= 0) this.wreck(v);
          return;
        }
      }
    }
  }

  private explode(s: Shot) {
    const rad = s.kind === "rocket" ? 86 : s.kind === "shell" ? 52 : s.kind === "mine" ? 70 : 74;
    const dmg = s.kind === "shell" ? 46 : s.dmg;
    this.burst(s.x, s.y, 16, "#e25b2a", 16);
    this.burst(s.x, s.y, 28, "#f0c36a", 8);
    this.shake = Math.min(16, this.shake + rad * 0.06);
    this.sfx.gun("boom");
    const p = this.playerPos();
    const pd = Math.hypot(p.x - s.x, p.y - s.y);
    if (pd < rad) this.hurtPlayer(dmg * (1 - pd / rad));
    for (const a of this.actors) {
      if (a.dead) continue;
      const d = Math.hypot(a.x - s.x, a.y - s.y);
      if (d < rad) this.hurtActor(a, dmg * (1 - d / rad), s.team);
    }
    for (const v of this.vehicles) {
      if (!v.alive || v.kind === "boat") continue;
      const d = Math.hypot(v.x - s.x, v.y - s.y);
      if (d < rad + 10) {
        v.hp -= dmg * (1 - d / (rad + 10)) * 0.8;
        if (v.hp <= 0) this.wreck(v);
      }
    }
  }

  private burst(x: number, y: number, z: number, color: string, n: number) {
    let left = n;
    for (const p of this.particles) {
      if (p.on) continue;
      const a = Math.random() * Math.PI * 2;
      const sp = 30 + Math.random() * 90;
      p.on = true;
      p.x = x;
      p.y = y;
      p.z = z;
      p.vx = Math.cos(a) * sp;
      p.vy = Math.sin(a) * sp;
      p.vz = 40 + Math.random() * 80;
      p.ttl = 0.35 + Math.random() * 0.35;
      p.max = p.ttl;
      p.color = color;
      p.size = 2 + Math.random() * 3;
      left--;
      if (left <= 0) break;
    }
  }

  private floater(x: number, y: number, text: string) {
    this.floaters.push({ x, y, text, ttl: 1.1 });
  }

  hurtPlayer(dmg: number) {
    if (this.player.invuln > 0 || dmg <= 0) return;
    let left = dmg;
    if (this.player.armor > 0) {
      const soak = Math.min(this.player.armor, left * 0.65);
      this.player.armor -= soak;
      left -= soak;
    }
    this.player.hp -= left;
    this.player.flash = 0.1;
    this.shake = Math.min(12, this.shake + 3);
    if (this.player.hp <= 0) this.respawn();
  }

  private respawn() {
    const spot = PLACES.find((p) => p.id === "shop") ?? PLACES[0];
    if (this.player.vehicleId != null) {
      const v = this.vehicles[this.player.vehicleId];
      if (v) this.unload(v, spot);
    }
    this.player.vehicleId = null;
    this.player.onDeck = false;
    this.player.x = spot.x;
    this.player.y = spot.y + 20;
    this.player.hp = 100;
    this.player.armor = 0;
    this.player.invuln = 2;
    this.cash = Math.max(0, this.cash - 120);
    this.say("Probral ses v bistru. Čtvrť si nechá 120 Kč.");
    if (this.mission?.kind === "protect" || this.mission?.kind === "bomb") {
      this.failMission();
    }
  }

  private hurtActor(a: Actor, dmg: number, by: "player" | "enemy") {
    if (a.dead || dmg <= 0) return;
    a.hp -= dmg;
    a.flash = 0.08;
    if (a.kind === "civil") a.flee = 2.4;
    if (a.kind === "hostile") a.flee = 0;
    if (a.hp > 0) return;
    a.dead = true;
    a.deadTtl = 2.4;
    a.hp = 0;
    if (a.vehicleId != null) {
      const v = this.vehicles[a.vehicleId];
      if (v) v.passengers = v.passengers.filter((id) => id !== a.id);
      a.vehicleId = null;
    }
    if (by === "player" && a.kind === "hostile") {
      this.cash += 15;
      this.floater(a.x, a.y, "+15");
    }
    if (by === "player" && a.kind === "civil") {
      this.cash = Math.max(0, this.cash - 40);
      this.say("Civilista. Čtvrť si to pamatuje.");
    }
    if (a.kind === "crew") this.say(`${a.name} padl.`);
    const m = this.mission;
    if (m?.kind === "hit" && m.target === a.id) {
      this.cash += 260;
      this.floater(a.x, a.y, "+260");
      this.sfx.cash();
      this.mission = null;
      this.say("Zásah hotový.");
    }
    if (m?.kind === "protect" && m.vip === a.id) this.failMission();
    if (m?.kind === "taxi" && m.fare === a.id) this.failMission();
  }

  private wreck(v: Vehicle) {
    if (!v.alive) return;
    v.alive = false;
    v.speed = 0;
    this.burst(v.x, v.y, 18, "#e25b2a", 18);
    this.sfx.gun("boom");
    this.shake = Math.min(14, this.shake + 6);
    const spot = { x: v.x + 30, y: v.y + 20 };
    if (this.player.vehicleId === v.id) {
      this.player.vehicleId = null;
      this.player.onDeck = false;
      const land = this.pushLand(spot.x, spot.y, this.player.r);
      this.player.x = land.x;
      this.player.y = land.y;
      this.hurtPlayer(22);
      this.say("Vrak. Vystoupils včas, skoro.");
    }
    this.unload(v, spot);
  }

  private unload(v: Vehicle, spot: { x: number; y: number }) {
    let i = 0;
    for (const id of v.passengers) {
      const a = this.actors.find((x) => x.id === id);
      if (!a) continue;
      a.vehicleId = null;
      const land = this.pushLand(spot.x + i * 14, spot.y, a.r);
      a.x = land.x;
      a.y = land.y;
      i++;
    }
    v.passengers = [];
  }

  private toggleVehicle() {
    const current = this.driven();
    if (current) {
      this.exitVehicle(current);
      return;
    }
    let best: Vehicle | null = null;
    let bestD = 46;
    for (const v of this.vehicles) {
      if (!v.alive) continue;
      const d = Math.hypot(v.x - this.player.x, v.y - this.player.y);
      if (d < bestD + this.spec(v).radius * 0.2) {
        best = v;
        bestD = d;
      }
    }
    if (!best || bestD > this.spec(best).radius + 26) {
      this.say("Žádné auto v dosahu.");
      return;
    }
    this.player.vehicleId = best.id;
    this.player.onDeck = false;
    this.player.deckX = 0;
    this.player.deckY = 0;
    this.lowFuelSaid = false;
    this.syncRider();
    this.boardCrew(best, 80);
    this.say(`${this.spec(best).name}. ${best.passengers.length + 1}/${this.spec(best).seats} míst.`);
  }

  private exitVehicle(v: Vehicle) {
    if (v.kind === "boat" && !this.boatNearPier(v)) {
      this.say("Přiraž ke molu.");
      return;
    }
    const f = forwardFromYaw(v.yaw);
    const r = rightOf(f);
    const spot =
      v.kind === "boat"
        ? { x: 700, y: 1288 }
        : { x: v.x + r.x * (this.spec(v).radius + 18), y: v.y + r.y * (this.spec(v).radius + 18) };
    this.player.vehicleId = null;
    this.player.onDeck = false;
    const land = this.pushLand(spot.x, spot.y, this.player.r);
    this.player.x = land.x;
    this.player.y = land.y;
    this.unload(v, { x: land.x + 16, y: land.y });
    this.say("Pěšky.");
  }

  private boatNearPier(v: Vehicle) {
    return Math.hypot(v.x - 710, v.y - 1380) < 120;
  }

  private toggleDeck() {
    const v = this.driven();
    if (!v || v.kind !== "boat") return;
    this.player.onDeck = !this.player.onDeck;
    this.player.deckX = 0;
    this.player.deckY = this.player.onDeck ? -8 : 0;
    this.say(this.player.onDeck ? "Na palubě. Loď pluje setrvačností." : "U kormidla.");
    this.syncRider();
  }

  private dropCrew() {
    const v = this.driven();
    if (!v) return;
    const idx = v.passengers.findIndex((id) => this.actors.some((a) => a.id === id && a.kind === "crew"));
    if (idx < 0) {
      this.say("V partě tu nikdo nesedí.");
      return;
    }
    const id = v.passengers[idx];
    if (id == null) return;
    v.passengers.splice(idx, 1);
    const a = this.actors.find((x) => x.id === id);
    if (!a) return;
    a.vehicleId = null;
    const land = this.pushLand(v.x + 24, v.y + 16, a.r);
    a.x = land.x;
    a.y = land.y;
    this.say(`${a.name} vystoupil.`);
  }

  private tryBoardNearby(dt: number) {
    void dt;
    const v = this.driven();
    if (!v || this.player.onDeck) return;
    this.boardCrew(v, 62);
  }

  private boardCrew(v: Vehicle, range: number) {
    const seats = this.spec(v).seats - 1;
    for (const a of this.actors) {
      if (a.kind !== "crew" || a.dead || a.vehicleId != null) continue;
      if (v.passengers.length >= seats) break;
      if (Math.hypot(a.x - v.x, a.y - v.y) > range) continue;
      a.vehicleId = v.id;
      v.passengers.push(a.id);
    }
  }

  private livingCrew() {
    return this.actors.filter((a) => a.kind === "crew" && !a.dead).length;
  }

  private syncRider() {
    const v = this.driven();
    if (!v) return;
    if (v.kind === "boat" && this.player.onDeck) {
      const f = forwardFromYaw(v.yaw);
      const r = rightOf(f);
      this.player.x = v.x + f.x * this.player.deckY + r.x * this.player.deckX;
      this.player.y = v.y + f.y * this.player.deckY + r.y * this.player.deckX;
      return;
    }
    this.player.x = v.x;
    this.player.y = v.y;
  }

  private updateCamera(dt: number) {
    let tx = this.player.x;
    let ty = this.player.y;
    const v = this.driven();
    if (v && !this.player.onDeck) {
      const f = forwardFromYaw(v.yaw);
      tx += f.x * 70;
      ty += f.y * 70;
    }
    const k = 1 - Math.exp(-4.5 * dt);
    this.camX += (tx - this.camX) * k;
    this.camY += (ty - this.camY) * k;
  }

  private updateActors(dt: number) {
    this.hostileAcc -= dt;
    const hostiles = this.actors.filter((a) => a.kind === "hostile" && !a.dead).length;
    if (this.hostileAcc <= 0 && hostiles < 4) {
      this.hostileAcc = 14;
      this.spawnHostile(1310, 820 + Math.random() * 120, false);
    }
    for (const a of this.actors) {
      a.cool = Math.max(0, a.cool - dt);
      a.flash = Math.max(0, a.flash - dt);
      a.flee = Math.max(0, a.flee - dt);
      if (a.dead) {
        a.deadTtl -= dt;
        continue;
      }
      if (a.vehicleId != null) {
        this.passengerShoot(a, dt);
        continue;
      }
      if (a.kind === "crew") this.crewThink(a, dt);
      else if (a.kind === "hostile") this.hostileThink(a, dt);
      else if (a.kind === "civil" || a.kind === "fare" || a.kind === "vip") this.wander(a, dt, a.kind === "vip" ? 46 : 70);
      const pushed = this.pushLand(a.x, a.y, a.r);
      a.x = pushed.x;
      a.y = pushed.y;
    }
    this.actors = this.actors.filter((a) => !a.dead || a.deadTtl > 0);
  }

  private wander(a: Actor, dt: number, speed: number) {
    if (a.waypoints.length === 0) return;
    if (a.flee > 0) {
      const p = this.playerPos();
      const d = norm(a.x - p.x, a.y - p.y);
      a.x += d.x * 120 * dt;
      a.y += d.y * 120 * dt;
      return;
    }
    const wp = a.waypoints[a.wp % a.waypoints.length];
    if (!wp) return;
    const d = norm(wp.x - a.x, wp.y - a.y);
    const dist = Math.hypot(wp.x - a.x, wp.y - a.y);
    if (dist < 18) a.wp = (a.wp + 1) % a.waypoints.length;
    else {
      a.x += d.x * speed * dt;
      a.y += d.y * speed * dt;
      a.yaw = yawFromDir(d.x, d.y);
    }
  }

  private crewThink(a: Actor, dt: number) {
    const p = this.playerPos();
    const dist = Math.hypot(p.x - a.x, p.y - a.y);
    const foe = this.nearest(a, "hostile", 210);
    if (foe && a.cool <= 0 && this.los(a.x, a.y, foe.x, foe.y)) {
      const d = norm(foe.x - a.x, foe.y - a.y);
      a.yaw = yawFromDir(d.x, d.y);
      this.spawnWeapon("pistol", a.x, a.y, d, "player", -1);
      a.cool = 0.7;
    }
    if (dist > 42) {
      const d = norm(p.x - a.x, p.y - a.y);
      a.x += d.x * 150 * dt;
      a.y += d.y * 150 * dt;
      if (!foe) a.yaw = yawFromDir(d.x, d.y);
    }
    this.separate(a);
  }

  private hostileThink(a: Actor, dt: number) {
    const targets: { x: number; y: number }[] = [];
    targets.push(this.playerPos());
    for (const o of this.actors) {
      if (!o.dead && (o.kind === "crew" || o.kind === "vip") && o.vehicleId == null) targets.push(o);
    }
    let best: { x: number; y: number } | null = null;
    let bestD = 250;
    for (const t of targets) {
      const d = Math.hypot(t.x - a.x, t.y - a.y);
      if (d < bestD) {
        best = t;
        bestD = d;
      }
    }
    if (!best) {
      this.wander(a, dt, 64);
      return;
    }
    const d = norm(best.x - a.x, best.y - a.y);
    a.yaw = yawFromDir(d.x, d.y);
    if (bestD > 78) {
      a.x += d.x * 92 * dt;
      a.y += d.y * 92 * dt;
    }
    if (bestD < 200 && a.cool <= 0 && this.los(a.x, a.y, best.x, best.y)) {
      this.spawnWeapon("smg", a.x, a.y, d, "enemy", -1);
      a.cool = 0.42;
    }
    this.separate(a);
  }

  private passengerShoot(a: Actor, _dt: number) {
    if (a.kind !== "crew" && a.kind !== "hostile") return;
    const foeKind = a.kind === "crew" ? "hostile" : "crew";
    const foe = this.nearest(a, foeKind, 200) ?? (a.kind === "hostile" ? this.asActorPoint() : null);
    if (!foe || a.cool > 0) return;
    const d = norm(foe.x - a.x, foe.y - a.y);
    this.spawnWeapon("pistol", a.x, a.y, d, a.kind === "crew" ? "player" : "enemy", a.vehicleId ?? -1);
    a.cool = 0.85;
  }

  private asActorPoint(): { x: number; y: number } | null {
    return this.playerPos();
  }

  private nearest(from: Actor, kind: ActorKind, range: number) {
    let best: Actor | null = null;
    let bestD = range;
    for (const a of this.actors) {
      if (a.dead || a.kind !== kind || a.vehicleId != null) continue;
      const d = Math.hypot(a.x - from.x, a.y - from.y);
      if (d < bestD) {
        best = a;
        bestD = d;
      }
    }
    return best;
  }

  private separate(a: Actor) {
    for (const o of this.actors) {
      if (o === a || o.dead || o.vehicleId != null) continue;
      const dx = a.x - o.x;
      const dy = a.y - o.y;
      const d = Math.hypot(dx, dy);
      if (d > 0 && d < 18) {
        a.x += (dx / d) * 0.6;
        a.y += (dy / d) * 0.6;
      }
    }
  }

  private los(x1: number, y1: number, x2: number, y2: number) {
    for (let i = 1; i <= 5; i++) {
      const t = i / 6;
      if (buildingAt(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t)) return false;
    }
    return true;
  }

  private updateMission(dt: number) {
    const m = this.mission;
    if (!m) return;
    const p = this.playerPos();
    if (m.kind === "taxi") {
      if (m.stage === "pick" && this.driven()?.kind === "taxi" && Math.hypot(p.x - m.px, p.y - m.py) < 48) {
        const v = this.driven();
        if (v && v.passengers.length < this.spec(v).seats - 1) {
          const fare = this.actors.find((a) => a.id === m.fare);
          if (fare && !fare.dead) {
            fare.vehicleId = v.id;
            if (!v.passengers.includes(fare.id)) v.passengers.push(fare.id);
            m.stage = "ride";
            this.say("Host nastoupil. Jeď na značku.");
          }
        } else if (this.toastTtl <= 0) this.say("Není místo. Vysad partu klávesou X.");
      } else if (m.stage === "ride") {
        const fare = this.actors.find((a) => a.id === m.fare);
        if (fare && !fare.dead && fare.vehicleId == null) {
          m.stage = "pick";
          m.px = fare.x;
          m.py = fare.y;
        } else if (Math.hypot(p.x - m.dx, p.y - m.dy) < 50) {
          const pay = 90 + Math.round(Math.hypot(m.dx - m.px, m.dy - m.py) * 0.12);
          this.cash += pay;
          this.floater(p.x, p.y, `+${pay}`);
          this.sfx.cash();
          this.removeActor(m.fare);
          this.mission = null;
          this.say(`Host vystoupil. ${pay} Kč.`);
        }
      }
    }
    if (m.kind === "protect") {
      m.left -= dt;
      m.wave -= dt;
      if (m.wave <= 0) {
        m.wave = 6;
        this.spawnHostile(p.x + 180, p.y + (Math.random() > 0.5 ? 80 : -80), true);
      }
      if (m.left <= 0) {
        const vip = this.actors.find((a) => a.id === m.vip && !a.dead);
        if (vip) {
          this.cash += 300;
          this.floater(vip.x, vip.y, "+300");
          this.sfx.cash();
          this.removeActor(vip.id);
          this.mission = null;
          this.say("Klient žije. 300 Kč.");
        }
      }
    }
    if (m.kind === "bomb" && m.stage === "run") {
      m.fuse -= dt;
      if (m.fuse <= 0) {
        const fake = this.blankShot();
        fake.x = m.x;
        fake.y = m.y;
        fake.dmg = 96;
        fake.kind = "rocket";
        fake.team = "player";
        this.explode(fake);
        const d = Math.hypot(this.player.x - m.x, this.player.y - m.y);
        if (this.player.hp > 0 && d > 100) {
          this.cash += 280;
          this.floater(this.player.x, this.player.y, "+280");
          this.sfx.cash();
          this.say("Nálož spadla. 280 Kč.");
        } else if (this.player.hp > 0) this.say("Moc blízko. Odměna propadla.");
        this.mission = null;
      }
    }
  }

  private failMission() {
    if (!this.mission) return;
    if (this.mission.kind === "taxi") this.removeActor(this.mission.fare);
    if (this.mission.kind === "protect") this.removeActor(this.mission.vip);
    this.mission = null;
    this.say("Zakázka selhala.");
  }

  private removeActor(id: number) {
    const a = this.actors.find((x) => x.id === id);
    if (!a) return;
    if (a.vehicleId != null) {
      const v = this.vehicles[a.vehicleId];
      if (v) v.passengers = v.passengers.filter((pid) => pid !== id);
    }
    this.actors = this.actors.filter((x) => x.id !== id);
  }

  startMission(kind: MissionKind) {
    this.clearMissionActors();
    this.mission = null;
    if (kind === "taxi") {
      const fare = this.makeActor("fare", "Host", 1000, 1070);
      this.mission = { kind, stage: "pick", fare: fare.id, px: 1000, py: 1070, dx: 520, dy: 270 };
      this.say("Štafeta. Vyzvedni hosta na nábřežní třídě.");
    } else if (kind === "deliver") {
      this.mission = { kind, stage: "get", ax: 310, ay: 480, bx: 1500, by: 270 };
      this.say("Balík čeká u východní silnice.");
    } else if (kind === "hit") {
      const t = this.spawnHostile(1310, 760, true);
      t.hp = 150;
      t.maxHp = 150;
      t.name = "Cíl";
      this.mission = { kind, target: t.id };
      this.say("Cíl je na východní třídě.");
    } else if (kind === "protect") {
      const vip = this.makeActor("vip", "Klient", 520, 1070);
      vip.waypoints = [
        { x: 520, y: 1070 },
        { x: 900, y: 1070 },
        { x: 520, y: 1070 },
      ];
      this.mission = { kind, vip: vip.id, left: 28, wave: 4 };
      this.say("Drž se u klienta.");
    } else {
      this.mission = { kind: "bomb", stage: "go", x: 1310, y: 1070, fuse: 0 };
      this.say("Nálož patří na křižovatku u vody.");
    }
    this.panel = "none";
    this.rev++;
  }

  cancelMission() {
    this.clearMissionActors();
    this.mission = null;
    this.panel = "none";
    this.say("Zakázka zrušená.");
  }

  private clearMissionActors() {
    const m = this.mission;
    if (!m) return;
    if (m.kind === "taxi") this.removeActor(m.fare);
    if (m.kind === "protect") this.removeActor(m.vip);
  }

  buyFood() {
    if (this.player.hp >= 100) {
      this.say("Máš dost.");
      return;
    }
    this.pay(PRICE.food, () => {
      this.player.hp = Math.min(100, this.player.hp + 40);
      this.say("Guláš. Životy doplněné.");
    });
  }

  buyArmor() {
    if (this.player.armor >= 100) {
      this.say("Vesta je celá.");
      return;
    }
    this.pay(PRICE.armor, () => {
      this.player.armor = Math.min(100, this.player.armor + 50);
      this.say("Vesta sedí.");
    });
  }

  buyAmmo() {
    this.pay(PRICE.ammo, () => {
      const pack = [30, 70, 2, 1, 50][this.weapon] ?? 20;
      this.ammo[this.weapon] = (this.ammo[this.weapon] ?? 0) + pack;
      this.say("Náboje v kapse.");
    });
  }

  buyOutfit(index: number) {
    if (this.outfit === index) return;
    this.pay(PRICE.outfit, () => {
      this.outfit = index;
      this.say(index === 0 ? "Bunda." : index === 1 ? "Čepice." : "Ulízaný účes.");
    });
  }

  recruit() {
    if (this.livingCrew() >= 3) {
      this.say("Parta je plná.");
      return;
    }
    this.pay(PRICE.recruit, () => {
      const n = this.livingCrew();
      const place = PLACES.find((p) => p.id === "crew") ?? PLACES[0];
      const a = this.makeActor("crew", CREW_NAMES[n] ?? "Posila", place.x + 18, place.y + 10);
      a.hp = 80;
      a.maxHp = 80;
      this.say(`${a.name} jde s tebou.`);
    });
  }

  refuel() {
    const v = this.driven();
    if (!v) {
      this.say("Nejdřív nasedni.");
      return;
    }
    const cost = Math.ceil((100 - v.fuel) * 0.85);
    if (cost <= 0) {
      this.say("Plná nádrž.");
      return;
    }
    this.pay(cost, () => {
      v.fuel = 100;
      this.say("Nádrž plná.");
    });
  }

  repair() {
    const v = this.driven();
    if (!v) {
      this.say("Není co opravovat.");
      return;
    }
    const spec = this.spec(v);
    const cost = Math.ceil((spec.hp - v.hp) * 0.9);
    if (cost <= 0) {
      this.say("Bez škrábance.");
      return;
    }
    this.pay(cost, () => {
      v.hp = spec.hp;
      this.say("Dílna hotová.");
    });
  }

  wash() {
    const v = this.driven();
    if (!v) {
      this.say("Není co mýt.");
      return;
    }
    if (v.dirt < 4) {
      this.say("Čisté auto.");
      return;
    }
    this.pay(PRICE.wash, () => {
      v.dirt = 0;
      this.say("Lak se leskne.");
    });
  }

  paint(color: string) {
    const v = this.driven();
    if (!v) {
      this.say("Není co lakovat.");
      return;
    }
    this.pay(PRICE.outfit, () => {
      v.color = color;
      this.say("Nový lak.");
    });
  }

  private pay(cost: number, done: () => void) {
    if (this.cash < cost) {
      this.say(`Chybí ${cost - this.cash} Kč.`);
      return;
    }
    this.cash -= cost;
    done();
    this.rev++;
    this.save();
  }

  private seedPeople() {
    const civils: { x: number; y: number; path: { x: number; y: number }[] }[] = [
      { x: 400, y: 670, path: [{ x: 400, y: 670 }, { x: 900, y: 670 }, { x: 400, y: 670 }] },
      { x: 1400, y: 270, path: [{ x: 1400, y: 270 }, { x: 800, y: 270 }] },
      { x: 400, y: 1070, path: [{ x: 400, y: 1070 }, { x: 1100, y: 1070 }] },
      { x: 310, y: 800, path: [{ x: 310, y: 500 }, { x: 310, y: 900 }] },
      { x: 1500, y: 1070, path: [{ x: 1500, y: 1070 }, { x: 900, y: 1070 }] },
    ];
    for (const c of civils) {
      const a = this.makeActor("civil", "Chodec", c.x, c.y);
      a.waypoints = c.path;
    }
    this.spawnHostile(1310, 780, false);
    this.spawnHostile(1310, 920, false);
    this.spawnHostile(1000, 1070, false);
    this.spawnHostile(1730, 1070, false);
  }

  private makeActor(kind: ActorKind, name: string, x: number, y: number): Actor {
    const a: Actor = {
      id: this.nid(),
      kind,
      name,
      x,
      y,
      hp: kind === "hostile" ? 55 : 40,
      maxHp: kind === "hostile" ? 55 : 40,
      yaw: 0,
      r: 11,
      cool: 0,
      flash: 0,
      dead: false,
      deadTtl: 0,
      vehicleId: null,
      waypoints: [],
      wp: 0,
      flee: 0,
    };
    this.actors.push(a);
    return a;
  }

  private spawnHostile(x: number, y: number, aggressive: boolean) {
    const land = this.pushLand(x, y, 11);
    const a = this.makeActor("hostile", aggressive ? "Ozbrojený" : "Hlídka", land.x, land.y);
    a.waypoints = [
      { x: 1310, y: 760 },
      { x: 1310, y: 980 },
      { x: 1000, y: 1070 },
    ];
    a.cool = Math.random();
    return a;
  }

  save() {
    try {
      const data = {
        v: 1,
        cash: this.cash,
        hp: this.player.hp,
        armor: this.player.armor,
        ammo: this.ammo,
        outfit: this.outfit,
        weapon: this.weapon,
        vehicles: this.vehicles.map((v) => ({
          id: v.id,
          x: v.x,
          y: v.y,
          yaw: v.yaw,
          fuel: v.fuel,
          dirt: v.dirt,
          hp: v.hp,
          color: v.color,
          alive: v.alive,
        })),
        crew: this.actors.filter((a) => a.kind === "crew" && !a.dead).map((a) => a.name),
      };
      localStorage.setItem(SAVE_KEY, JSON.stringify(data));
    } catch {
      /* ignore quota */
    }
  }

  load(): boolean {
    try {
      const raw = localStorage.getItem(SAVE_KEY);
      if (!raw) return false;
      const data = JSON.parse(raw) as {
        v: number;
        cash: number;
        hp: number;
        armor: number;
        ammo: number[];
        outfit: number;
        weapon: number;
        vehicles: { id: number; x: number; y: number; yaw: number; fuel: number; dirt: number; hp: number; color: string; alive: boolean }[];
        crew: string[];
      };
      if (data.v !== 1 || !Array.isArray(data.vehicles)) return false;
      this.cash = data.cash;
      this.player.hp = data.hp;
      this.player.armor = data.armor;
      this.ammo = data.ammo.slice(0, 5);
      while (this.ammo.length < 5) this.ammo.push(0);
      this.outfit = data.outfit;
      this.weapon = data.weapon % 5;
      for (const saved of data.vehicles) {
        const v = this.vehicles[saved.id];
        if (!v) continue;
        v.x = saved.x;
        v.y = saved.y;
        v.yaw = saved.yaw;
        v.turret = saved.yaw;
        v.fuel = saved.fuel;
        v.dirt = saved.dirt;
        v.hp = saved.hp;
        v.color = saved.color;
        v.alive = saved.alive;
        v.speed = 0;
        v.passengers = [];
      }
      this.actors = this.actors.filter((a) => a.kind !== "crew");
      const bar = PLACES.find((p) => p.id === "crew") ?? PLACES[0];
      data.crew.slice(0, 3).forEach((name, i) => {
        const a = this.makeActor("crew", name, bar.x + 16 + i * 12, bar.y + 16);
        a.hp = 80;
        a.maxHp = 80;
      });
      this.player.vehicleId = null;
      this.player.onDeck = false;
      this.player.x = bar.x;
      this.player.y = bar.y + 36;
      this.camX = this.player.x;
      this.camY = this.player.y;
      this.mission = null;
      this.playing = true;
      this.panel = "none";
      this.sfx.unlock();
      this.say("Čtvrť je, kde jsi ji nechal.");
      this.rev++;
      return true;
    } catch {
      return false;
    }
  }
}

const MAP_W = 1978;
