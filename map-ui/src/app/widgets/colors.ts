const hex = (s: string) => [1, 3, 5].map(i => parseInt(s.slice(i, i + 2), 16));

/** Interpolation linéaire entre des couleurs repères (t dans [0, 1]). */
export function ramp(stops: string[], t: number) {
  const x = Math.min(Math.max(t, 0), 1) * (stops.length - 1);
  const i = Math.min(Math.floor(x), stops.length - 2);
  const a = hex(stops[i]), b = hex(stops[i + 1]);
  return `rgb(${a.map((v, k) => Math.round(v + (b[k] - v) * (x - i))).join(',')})`;
}

export const DIVERGING = ['#2c7bb6', '#abd9e9', '#ffffbf', '#fdae61', '#d7191c'];
export const SEQUENTIAL = ['#eff3ff', '#9ecae1', '#3182bd', '#08306b'];

export const colorAt = (diverging: boolean, t: number) => ramp(diverging ? DIVERGING : SEQUENTIAL, t);
export const gradient = (diverging: boolean) =>
  `linear-gradient(to right, ${[0, .25, .5, .75, 1].map(t => colorAt(diverging, t)).join(',')})`;
