export class Sfx {
  private ctx: AudioContext | null = null;
  private osc: OscillatorNode | null = null;
  private gain: GainNode | null = null;
  muted = false;

  unlock() {
    if (!this.ctx) {
      const Ctx = window.AudioContext;
      this.ctx = new Ctx();
      const osc = this.ctx.createOscillator();
      const gain = this.ctx.createGain();
      osc.type = "sawtooth";
      osc.frequency.value = 46;
      gain.gain.value = 0;
      osc.connect(gain);
      gain.connect(this.ctx.destination);
      osc.start();
      this.osc = osc;
      this.gain = gain;
    }
    if (this.ctx.state === "suspended") void this.ctx.resume();
  }

  private tone(freq: number, dur: number, type: OscillatorType, gain: number) {
    if (!this.ctx || this.muted) return;
    const t = this.ctx.currentTime;
    const osc = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    osc.type = type;
    osc.frequency.setValueAtTime(freq, t);
    g.gain.setValueAtTime(gain, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + dur);
    osc.connect(g);
    g.connect(this.ctx.destination);
    osc.start(t);
    osc.stop(t + dur + 0.02);
  }

  gun(kind: "light" | "heavy" | "boom" | "flame") {
    if (kind === "light") this.tone(520, 0.05, "square", 0.04);
    else if (kind === "heavy") this.tone(140, 0.12, "sawtooth", 0.07);
    else if (kind === "boom") this.tone(70, 0.28, "triangle", 0.12);
    else this.tone(90, 0.08, "sawtooth", 0.03);
  }

  cash() {
    this.tone(660, 0.07, "square", 0.04);
    this.tone(880, 0.09, "square", 0.03);
  }

  engine(amount: number) {
    if (!this.osc || !this.gain || !this.ctx || this.muted) return;
    const g = Math.max(0, Math.min(0.045, amount));
    this.gain.gain.setTargetAtTime(g, this.ctx.currentTime, 0.08);
    this.osc.frequency.setTargetAtTime(42 + amount * 900, this.ctx.currentTime, 0.08);
  }
}
