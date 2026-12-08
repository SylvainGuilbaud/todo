import { signal } from '@angular/core';

/** Zoom (molette, boutons) et déplacement (glisser) d'un SVG de viewBox w × h. */
export class Viewport {
  readonly view = signal({ x: 0, y: 0, k: 1 });
  private drag: { x: number; y: number; vx: number; vy: number } | null = null;
  private moved = false;

  constructor(private readonly w: number, private readonly h: number, private readonly maxK = 12) {}

  get transform() { const v = this.view(); return `translate(${v.x},${v.y}) scale(${v.k})`; }
  /** Vrai pendant un glissement, et pour le « click » qui le suit (à ignorer). */
  get dragging() { return this.moved; }

  reset() { this.view.set({ x: 0, y: 0, k: 1 }); }
  /** Cadre l'emprise [x0, y0, x1, y1] (coordonnées du viewBox) avec une marge. */
  fit([x0, y0, x1, y1]: [number, number, number, number], maxFit = 8) {
    const pad = 50;
    const dx = Math.max(x1 - x0, 40) + 2 * pad, dy = Math.max(y1 - y0, 40) + 2 * pad;
    const k = Math.min(Math.max(Math.min(this.w / dx, this.h / dy), 1), maxFit);
    const cx = (x0 + x1) / 2, cy = (y0 + y1) / 2;
    this.view.set(k === 1 ? { x: 0, y: 0, k } : { x: this.w / 2 - k * cx, y: this.h / 2 - k * cy, k });
  }
  zoomBy(f: number) { this.zoomAt(f, this.w / 2, this.h / 2); }

  wheel(e: WheelEvent) {
    e.preventDefault();
    const p = this.local(e);
    this.zoomAt(e.deltaY < 0 ? 1.2 : 1 / 1.2, p.x, p.y);
  }
  down(e: PointerEvent) {
    const p = this.local(e);
    this.drag = { x: p.x, y: p.y, vx: this.view().x, vy: this.view().y };
    this.moved = false;
  }
  move(e: PointerEvent) {
    if (!this.drag) return;
    const p = this.local(e);
    const dx = p.x - this.drag.x, dy = p.y - this.drag.y;
    if (Math.abs(dx) + Math.abs(dy) > 3) this.moved = true;
    if (this.moved) this.view.update(v => ({ ...v, x: this.drag!.vx + dx, y: this.drag!.vy + dy }));
  }
  up() {
    this.drag = null;
    setTimeout(() => (this.moved = false));  // laisse passer le « click » qui suit un glissement
  }

  private local(e: { clientX: number; clientY: number; currentTarget: EventTarget | null }) {
    const svg = e.currentTarget as SVGSVGElement;
    const r = svg.getBoundingClientRect();
    return { x: ((e.clientX - r.left) / r.width) * this.w, y: ((e.clientY - r.top) / r.height) * this.h };
  }
  private zoomAt(factor: number, px: number, py: number) {
    this.view.update(v => {
      const k = Math.min(Math.max(v.k * factor, 1), this.maxK);
      const f = k / v.k;
      return k === 1 ? { x: 0, y: 0, k } : { x: px - (px - v.x) * f, y: py - (py - v.y) * f, k };
    });
  }
}
