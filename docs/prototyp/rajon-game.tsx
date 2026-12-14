import { useEffect, useRef, useState, type PointerEvent as ReactPointerEvent, type ReactNode, type RefObject } from "react";
import {
  Anchor,
  Banknote,
  Car,
  Crosshair,
  Flag,
  Fuel,
  Heart,
  Pause,
  Shield,
  Users,
  Wrench,
} from "lucide-react";
import { PRICE } from "@/game/data";
import { drawWorld } from "@/game/draw";
import { GameSim, type MissionKind, type Panel, type UiSnap } from "@/game/sim";

const PAINTS = ["#e25b2a", "#f4efe4", "#164e56", "#2c3328", "#f0c36a"];

export function RajonGame() {
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const simRef = useRef<GameSim | null>(null);
  const [ui, setUi] = useState<UiSnap | null>(null);

  useEffect(() => {
    const sim = new GameSim();
    simRef.current = sim;
    sim.reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    const canvas = canvasRef.current;
    const ctx = canvas?.getContext("2d");
    if (!canvas || !ctx) return;

    let raf = 0;
    let last = performance.now();
    let acc = 0;
    let rev = -1;

    const frame = (now: number) => {
      const dt = Math.min(0.05, (now - last) / 1000);
      last = now;
      acc += dt;
      let steps = 0;
      while (acc >= 1 / 60 && steps < 5) {
        sim.step(1 / 60);
        acc -= 1 / 60;
        steps += 1;
      }
      const rect = canvas.getBoundingClientRect();
      const dpr = Math.min(2, window.devicePixelRatio || 1);
      const w = Math.max(1, rect.width);
      const h = Math.max(1, rect.height);
      sim.viewW = w;
      sim.viewH = h;
      const bw = Math.floor(w * dpr);
      const bh = Math.floor(h * dpr);
      if (canvas.width !== bw || canvas.height !== bh) {
        canvas.width = bw;
        canvas.height = bh;
      }
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      drawWorld(ctx, sim, w, h);
      if (sim.rev !== rev) {
        rev = sim.rev;
        setUi(sim.snapshot());
      }
      raf = requestAnimationFrame(frame);
    };

    const onKey = (e: KeyboardEvent) => {
      if (e.type === "keydown") {
        if (e.repeat) return;
        sim.input.keys.add(e.code);
        if (["Space", "ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight"].includes(e.code)) e.preventDefault();
        if (e.code === "Escape") {
          if (sim.panel !== "none" && sim.panel !== "pause") sim.closePanel();
          else sim.togglePause();
          setUi(sim.snapshot());
        }
      } else {
        sim.input.keys.delete(e.code);
      }
    };
    const clearKeys = () => sim.input.keys.clear();
    const onHide = () => {
      if (document.hidden) sim.save();
    };
    window.addEventListener("keydown", onKey);
    window.addEventListener("keyup", onKey);
    window.addEventListener("blur", clearKeys);
    document.addEventListener("visibilitychange", onHide);
    setUi(sim.snapshot());
    raf = requestAnimationFrame(frame);

    return () => {
      cancelAnimationFrame(raf);
      window.removeEventListener("keydown", onKey);
      window.removeEventListener("keyup", onKey);
      window.removeEventListener("blur", clearKeys);
      document.removeEventListener("visibilitychange", onHide);
      sim.save();
    };
  }, []);

  function act(fn: (sim: GameSim) => void) {
    const sim = simRef.current;
    if (!sim) return;
    fn(sim);
    setUi(sim.snapshot());
  }

  function aimAt(e: ReactPointerEvent<HTMLCanvasElement>, down: boolean) {
    const rect = e.currentTarget.getBoundingClientRect();
    simRef.current?.pointer(e.clientX - rect.left, e.clientY - rect.top, down);
  }

  const playing = ui?.playing ?? false;

  return (
    <main className="relative h-dvh w-full select-none overflow-hidden bg-bg text-fg">
      <canvas
        ref={canvasRef}
        className="absolute inset-0 h-full w-full touch-none"
        onContextMenu={(e) => e.preventDefault()}
        onPointerDown={(e) => aimAt(e, true)}
        onPointerMove={(e) => aimAt(e, simRef.current?.input.mouseDown ?? false)}
        onPointerUp={(e) => aimAt(e, false)}
        onPointerLeave={(e) => aimAt(e, false)}
      />
      <div className="pointer-events-none absolute inset-0">
        {playing && ui ? <Hud ui={ui} onAct={act} /> : <StartScreen ui={ui} onAct={act} />}
        {playing && ui && ui.panel !== "none" ? <PanelSheet ui={ui} onAct={act} /> : null}
        {playing ? <TouchPads simRef={simRef} ui={ui} onAct={act} /> : null}
      </div>
    </main>
  );
}

function StartScreen({ ui, onAct }: { ui: UiSnap | null; onAct: (fn: (sim: GameSim) => void) => void }) {
  return (
    <div className="flex h-full items-end justify-center p-4 sm:items-center">
      <section className="pointer-events-auto w-full max-w-md rounded-lg border border-border bg-surface p-6">
        <p className="font-display text-xs tracking-widest text-accent">ČTVRŤ</p>
        <h1 className="mt-2 font-display text-5xl leading-none">Rajón</h1>
        <p className="mt-4 text-sm leading-relaxed text-muted">
          Vystup z auta, ber zakázky a naber partu. Malý tank přejede osobáky, velký i náklaďák a autobus.
          Na lodi pusť kormidlo a střílej z paluby.
        </p>
        <div className="mt-5 flex flex-col gap-3">
          <button
            type="button"
            className="h-12 rounded-lg bg-accent text-base font-semibold text-bg"
            onClick={() => onAct((sim) => sim.startNew())}
          >
            Start
          </button>
          {ui?.hasSave ? (
            <button
              type="button"
              className="h-12 rounded-lg border border-border bg-bg text-sm font-semibold"
              onClick={() => onAct((sim) => sim.load())}
            >
              Pokračovat
            </button>
          ) : null}
        </div>
        <p className="mt-4 text-xs leading-relaxed text-muted">
          WASD řídí, myš míří, mezerník střílí. E vozidlo, F čin, G mina, R paluba, X vysadit partu.
        </p>
      </section>
    </div>
  );
}

function Hud({ ui, onAct }: { ui: UiSnap; onAct: (fn: (sim: GameSim) => void) => void }) {
  return (
    <>
      <div className="absolute top-3 left-3 flex flex-col gap-2">
        <Bar icon={<Heart className="size-4" />} value={ui.hp} tone="accent" label="Životy" />
        <Bar icon={<Shield className="size-4" />} value={ui.armor} tone="fg" label="Štít" />
        <p className="flex items-center gap-2 text-sm font-semibold">
          <Banknote className="size-4 text-accent" />
          {Math.floor(ui.cash)} Kč
        </p>
        <button
          type="button"
          className="pointer-events-auto flex h-11 items-center gap-2 self-start rounded-lg border border-border bg-surface px-3 text-sm"
          onClick={() => onAct((sim) => sim.togglePause())}
        >
          <Pause className="size-4" />
          Pauza
        </button>
        <p className="flex items-center gap-2">
          <Crosshair className="size-4" />
          {ui.weapon}
          {ui.ammo >= 0 ? <span className="text-muted">{ui.ammo}</span> : null}
        </p>
        <p className="flex items-center gap-2 text-muted">
          <Users className="size-4" />
          {ui.crew}
          {ui.vehicle ? <span> · {ui.aboard + 1}/{ui.seats}</span> : null}
        </p>
      </div>
      <p className="absolute top-44 right-28 left-3 flex items-start gap-2 text-sm leading-snug sm:top-3 sm:right-40 sm:left-80">
        <Flag className="mt-0.5 size-4 shrink-0 text-accent" />
        <span>{ui.objective}</span>
      </p>
      {ui.vehicle ? (
        <div className="absolute bottom-36 left-3 flex flex-col gap-1 text-sm sm:bottom-4">
          <p className="flex items-center gap-2 font-semibold">
            {ui.boat ? <Anchor className="size-4" /> : <Car className="size-4" />}
            {ui.vehicle}
            {ui.onDeck ? <span className="text-muted">paluba</span> : null}
          </p>
          <p className="flex items-center gap-2 text-muted">
            <Fuel className="size-4" />
            {Math.round(ui.fuel)}
            <Wrench className="size-4" />
            {Math.round((ui.vhp / ui.vmax) * 100)}%
            <span>špína {Math.round(ui.dirt)}</span>
          </p>
        </div>
      ) : null}
      {ui.prompt ? (
        <p className="absolute bottom-36 left-1/2 w-max max-w-[90%] -translate-x-1/2 rounded-lg border border-border bg-surface px-3 py-2 text-sm sm:bottom-8">
          {ui.prompt}
        </p>
      ) : null}
      {ui.plant > 0.05 ? (
        <div className="absolute bottom-52 left-1/2 h-2 w-40 -translate-x-1/2 overflow-hidden rounded-full bg-border">
          <div className="h-full bg-accent" style={{ width: `${(ui.plant / 1.6) * 100}%` }} />
        </div>
      ) : null}
      {ui.toast ? (
        <p className="absolute top-28 left-1/2 w-max max-w-[90%] -translate-x-1/2 rounded-lg bg-surface px-3 py-2 text-sm">{ui.toast}</p>
      ) : null}
      <button
        type="button"
        aria-label="Pozastavit"
        className="pointer-events-auto absolute top-3 right-3 hidden h-11 w-11 items-center justify-center rounded-lg border border-border bg-surface sm:flex"
        onClick={() => onAct((sim) => sim.togglePause())}
      >
        <Pause className="size-5" />
      </button>
    </>
  );
}

function Bar({
  icon,
  value,
  tone,
  label,
}: {
  icon: ReactNode;
  value: number;
  tone: "accent" | "fg";
  label: string;
}) {
  return (
    <div className="flex items-center gap-2" aria-label={label}>
      {icon}
      <div className="h-2 w-28 overflow-hidden rounded-full bg-border">
        <div className={tone === "accent" ? "h-full bg-accent" : "h-full bg-fg"} style={{ width: `${Math.max(0, Math.min(100, value))}%` }} />
      </div>
    </div>
  );
}

function PanelSheet({ ui, onAct }: { ui: UiSnap; onAct: (fn: (sim: GameSim) => void) => void }) {
  return (
    <div className="flex h-full items-end justify-center p-3 sm:items-center">
      <section className="pointer-events-auto max-h-full w-full max-w-md overflow-y-auto rounded-lg border border-border bg-surface p-5">
        <PanelBody ui={ui} onAct={onAct} />
      </section>
    </div>
  );
}

function PanelBody({ ui, onAct }: { ui: UiSnap; onAct: (fn: (sim: GameSim) => void) => void }) {
  if (ui.panel === "shop") {
    return (
      <>
        <h2 className="font-display text-2xl">Bistro Hlad</h2>
        <p className="mt-1 text-sm text-muted">Jídlo, vesta, náboje, vzhled.</p>
        <div className="mt-4 flex flex-col gap-3">
          <Row label={`Guláš +40 životů · ${PRICE.food} Kč`} onClick={() => onAct((s) => s.buyFood())} />
          <Row label={`Vesta +50 štít · ${PRICE.armor} Kč`} onClick={() => onAct((s) => s.buyArmor())} />
          <Row label={`Náboje do zbraně · ${PRICE.ammo} Kč`} onClick={() => onAct((s) => s.buyAmmo())} />
          <Row label={`Bunda · ${PRICE.outfit} Kč`} onClick={() => onAct((s) => s.buyOutfit(0))} />
          <Row label={`Čepice · ${PRICE.outfit} Kč`} onClick={() => onAct((s) => s.buyOutfit(1))} />
          <Row label={`Účes · ${PRICE.outfit} Kč`} onClick={() => onAct((s) => s.buyOutfit(2))} />
          <Ghost label="Zavřít" onClick={() => onAct((s) => s.closePanel())} />
        </div>
      </>
    );
  }
  if (ui.panel === "garage") {
    const repair = Math.ceil((ui.vmax - ui.vhp) * 0.9);
    return (
      <>
        <h2 className="font-display text-2xl">Dílna</h2>
        <p className="mt-1 text-sm text-muted">{ui.vehicle ?? "Nasedni do auta, které chceš opravit."}</p>
        <div className="mt-4 flex flex-col gap-3">
          <Row label={`Opravit · ${repair} Kč`} onClick={() => onAct((s) => s.repair())} />
          <Row label={`Umýt lak · ${PRICE.wash} Kč`} onClick={() => onAct((s) => s.wash())} />
          <div className="flex gap-3">
            {PAINTS.map((color) => (
              <button
                key={color}
                type="button"
                aria-label="Lak"
                className="h-12 w-12 rounded-lg border border-border"
                style={{ backgroundColor: color }}
                onClick={() => onAct((s) => s.paint(color))}
              />
            ))}
          </div>
          <Ghost label="Zavřít" onClick={() => onAct((s) => s.closePanel())} />
        </div>
      </>
    );
  }
  if (ui.panel === "gas") {
    const cost = Math.ceil((100 - ui.fuel) * 0.85);
    return (
      <>
        <h2 className="font-display text-2xl">Benzín</h2>
        <p className="mt-1 text-sm text-muted">Nádrž {Math.round(ui.fuel)} ze 100.</p>
        <div className="mt-4 flex flex-col gap-3">
          <Row label={`Dotankovat · ${Math.max(0, cost)} Kč`} onClick={() => onAct((s) => s.refuel())} />
          <Ghost label="Zavřít" onClick={() => onAct((s) => s.closePanel())} />
        </div>
      </>
    );
  }
  if (ui.panel === "crew") {
    return (
      <>
        <h2 className="font-display text-2xl">Bar Posádka</h2>
        <p className="mt-1 text-sm text-muted">
          V partě {ui.crew} ze 3. Nasednou, když je v autě místo. Malé auto veze míň lidí než autobus.
        </p>
        <div className="mt-4 flex flex-col gap-3">
          <Row label={`Vzít někoho s sebou · ${PRICE.recruit} Kč`} onClick={() => onAct((s) => s.recruit())} />
          <Ghost label="Zavřít" onClick={() => onAct((s) => s.closePanel())} />
        </div>
      </>
    );
  }
  if (ui.panel === "missions") {
    const missions: { id: MissionKind; name: string; blurb: string }[] = [
      { id: "taxi", name: "Taxík", blurb: "Svez hosta Štafetou." },
      { id: "deliver", name: "Zásilka", blurb: "Dovez balík." },
      { id: "hit", name: "Zásah", blurb: "Zastav označeného." },
      { id: "protect", name: "Ochrana", blurb: "Udrž klienta naživu." },
      { id: "bomb", name: "Nálož", blurb: "Polož to a zmiz." },
    ];
    return (
      <>
        <h2 className="font-display text-2xl">Dispečink</h2>
        <p className="mt-1 text-sm text-muted">Jedna zakázka naráz. Značka na mapě je cíl.</p>
        <div className="mt-4 flex flex-col gap-3">
          {missions.map((m) => (
            <button
              key={m.id}
              type="button"
              className="rounded-lg border border-border bg-bg px-3 py-3 text-left"
              onClick={() => onAct((s) => s.startMission(m.id))}
            >
              <span className="block font-semibold">{m.name}</span>
              <span className="text-sm text-muted">{m.blurb}</span>
            </button>
          ))}
          {ui.mission ? <Ghost label="Zrušit zakázku" onClick={() => onAct((s) => s.cancelMission())} /> : null}
          <Ghost label="Zavřít" onClick={() => onAct((s) => s.closePanel())} />
        </div>
      </>
    );
  }
  return (
    <>
      <h2 className="font-display text-2xl">Pauza</h2>
      <div className="mt-4 flex flex-col gap-3">
        <Row label="Uložit čtvrť" onClick={() => onAct((s) => { s.save(); s.closePanel(); })} />
        <Ghost label="Zpět do hry" onClick={() => onAct((s) => s.closePanel())} />
      </div>
    </>
  );
}

function Row({ label, onClick }: { label: string; onClick: () => void }) {
  return (
    <button type="button" className="h-12 rounded-lg bg-accent px-3 text-sm font-semibold text-bg" onClick={onClick}>
      {label}
    </button>
  );
}

function Ghost({ label, onClick }: { label: string; onClick: () => void }) {
  return (
    <button type="button" className="h-12 rounded-lg border border-border bg-bg px-3 text-sm font-semibold" onClick={onClick}>
      {label}
    </button>
  );
}

function TouchPads({
  simRef,
  ui,
  onAct,
}: {
  simRef: RefObject<GameSim | null>;
  ui: UiSnap | null;
  onAct: (fn: (sim: GameSim) => void) => void;
}) {
  const onFoot = !ui?.vehicle || ui.onDeck;
  return (
    <div className="touch-only pointer-events-none absolute inset-x-0 bottom-0 items-end justify-between px-3 safe-pad">
      <Stick
        label="Pohyb"
        onChange={(x, y) => {
          const sim = simRef.current;
          if (!sim) return;
          sim.input.moveX = x;
          sim.input.moveY = y;
        }}
      />
      <div className="pointer-events-auto mb-2 flex flex-col items-end gap-2">
        <div className="flex gap-2">
          <Mini label="Čin" onHold={(d) => { const s = simRef.current; if (s) s.input.interactHeld = d; }} />
          <Mini label="Vůz" onHold={(d) => { const s = simRef.current; if (s) s.input.enterHeld = d; }} />
          <Mini label="Zbraň" onHold={(d) => { const s = simRef.current; if (s) s.input.cycleHeld = d; }} />
        </div>
        <div className="flex gap-2">
          {ui?.boat ? <Mini label="Paluba" onHold={(d) => { const s = simRef.current; if (s) s.input.deckHeld = d; }} /> : null}
          {ui?.vehicle && !ui.boat ? <Mini label="Mina" onHold={(d) => { const s = simRef.current; if (s) s.input.mineHeld = d; }} /> : null}
          {ui?.aboard ? <Mini label="Ven" onHold={(d) => { const s = simRef.current; if (s) s.input.dropHeld = d; }} /> : null}
          <Mini label="Úkol" onHold={(d) => { if (d) onAct((s) => s.openPanel("missions" as Panel)); }} />
        </div>
        {onFoot ? (
          <Stick
            label="Míření"
            onChange={(x, y, active) => {
              const sim = simRef.current;
              if (!sim) return;
              sim.input.aimX = x;
              sim.input.aimY = y;
              sim.input.aiming = active;
            }}
          />
        ) : (
          <button
            type="button"
            className="flex h-16 w-16 items-center justify-center rounded-full bg-accent text-bg"
            onPointerDown={(e) => {
              e.preventDefault();
              const s = simRef.current;
              if (s) s.input.fireHeld = true;
            }}
            onPointerUp={() => {
              const s = simRef.current;
              if (s) s.input.fireHeld = false;
            }}
            onPointerLeave={() => {
              const s = simRef.current;
              if (s) s.input.fireHeld = false;
            }}
          >
            Pal
          </button>
        )}
      </div>
    </div>
  );
}

function Mini({ label, onHold }: { label: string; onHold: (down: boolean) => void }) {
  return (
    <button
      type="button"
      className="h-12 min-w-12 rounded-lg border border-border bg-surface px-2 text-xs font-semibold"
      onPointerDown={(e) => {
        e.preventDefault();
        onHold(true);
      }}
      onPointerUp={() => onHold(false)}
      onPointerLeave={() => onHold(false)}
    >
      {label}
    </button>
  );
}

function Stick({
  label,
  onChange,
}: {
  label: string;
  onChange: (x: number, y: number, active: boolean) => void;
}) {
  const origin = useRef<{ x: number; y: number } | null>(null);
  const [knob, setKnob] = useState({ x: 0, y: 0 });

  function move(el: HTMLDivElement, clientX: number, clientY: number) {
    if (!origin.current) return;
    const rect = el.getBoundingClientRect();
    const max = rect.width * 0.34;
    let dx = clientX - origin.current.x;
    let dy = clientY - origin.current.y;
    const len = Math.hypot(dx, dy) || 1;
    if (len > max) {
      dx = (dx / len) * max;
      dy = (dy / len) * max;
    }
    setKnob({ x: dx, y: dy });
    onChange(dx / max, -dy / max, true);
  }

  return (
    <div
      role="presentation"
      aria-label={label}
      className="pointer-events-auto relative mb-2 h-28 w-28 rounded-full border border-border bg-surface/90"
      onPointerDown={(e) => {
        e.currentTarget.setPointerCapture(e.pointerId);
        e.preventDefault();
        origin.current = { x: e.clientX, y: e.clientY };
        move(e.currentTarget, e.clientX, e.clientY);
      }}
      onPointerMove={(e) => {
        if (origin.current) move(e.currentTarget, e.clientX, e.clientY);
      }}
      onPointerUp={() => {
        origin.current = null;
        setKnob({ x: 0, y: 0 });
        onChange(0, 0, false);
      }}
    >
      <span
        className="absolute top-1/2 left-1/2 h-12 w-12 rounded-full bg-accent"
        style={{ transform: `translate(calc(-50% + ${knob.x}px), calc(-50% + ${knob.y}px))` }}
      />
    </div>
  );
}
