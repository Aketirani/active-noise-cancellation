import { NOISE } from './parameters.js?v=25';
import { FS, METHODS } from './filters.js?v=25';
export const COLORS = ['#000000', '#0000ff', '#e61919', '#159f27', '#00a9c0', '#d000d0', '#d4ad00'];
export const OPT_COLORS = ['#374151', '#2563eb', '#ea580c', '#16a34a', '#0891b2', '#9333ea', '#db2777'];
const color = name => COLORS[Math.max(0, METHODS.indexOf(name))];
export function surface(el) {
  const rect = el.getBoundingClientRect(), ratio = window.devicePixelRatio || 1, w = rect.width, h = rect.height;
  if (!w || !h)return null;
  el.width = Math.round(w * ratio);
  el.height = Math.round(h * ratio);
  const ctx = el.getContext('2d');
  ctx.scale(ratio, ratio);
  return {ctx, w, h};
}
const legendStates = new WeakMap();
export function legend(el, names = METHODS, onChange = () => {}) {
  let state = legendStates.get(el);
  if (!state) {
    state = { hidden: new Set(), names: [], onChange };
    legendStates.set(el, state);
  }
  state.onChange = onChange;
  if (state.names.join('|') === names.join('|')) return;
  state.names = [...names];
  state.hidden = new Set([...state.hidden].filter(name => names.includes(name)));
  el.replaceChildren(...names.map((name, i) => {
    const button = document.createElement('button');
    const mark = document.createElement('i');
    button.type = 'button';
    button.setAttribute('aria-pressed', String(!state.hidden.has(name)));
    button.title = 'Toggle ' + name;
    mark.style.background = METHODS.includes(name) ? color(name) : OPT_COLORS[i % OPT_COLORS.length];
    button.append(mark, document.createTextNode(name));
    button.onclick = () => {
      if (state.hidden.has(name)) state.hidden.delete(name);
      else state.hidden.add(name);
      button.setAttribute('aria-pressed', String(!state.hidden.has(name)));
      state.onChange();
    };
    return button;
  }));
}

export function visibleSeries(el, series) {
  const hidden = legendStates.get(el)?.hidden;
  return series.filter(s => !hidden?.has(s.name));
}

export function resetLegend(el) {
  const state = legendStates.get(el);
  if (!state) return;
  state.hidden.clear();
  for (const button of el.querySelectorAll('button')) button.setAttribute('aria-pressed', 'true');
}

export function nearestIndex(positions, count, fraction) {
  if (!positions) return Math.round(Math.max(0, Math.min(1, fraction)) * Math.max(0, count - 1));
  return positions.reduce((best, p, i) => Math.abs(p - fraction) < Math.abs(positions[best] - fraction) ? i : best, 0);
}

// Only one tooltip may be active. A touch can leave a canvas focused even
// after tapping elsewhere, so dismiss explicitly rather than relying on blur.
let activeReadout = null;
const dismissDocuments = new WeakSet();

function hideReadout(el, readout) {
  readout.hidden = true;
  el.removeAttribute('aria-description');
  if (activeReadout?.el === el) activeReadout = null;
}

function showReadout(el, readout) {
  if (activeReadout && activeReadout.el !== el) {
    hideReadout(activeReadout.el, activeReadout.readout);
  }
  activeReadout = {el, readout};
  readout.hidden = false;
  el.setAttribute('aria-description', readout.textContent);
  const doc = el.ownerDocument;
  if (!dismissDocuments.has(doc)) {
    const dismissOutside = event => {
      if (!activeReadout || activeReadout.el.ownerDocument !== doc || event.target === activeReadout.el) return;
      const {el: canvas, readout: tooltip} = activeReadout;
      hideReadout(canvas, tooltip);
      if (doc.activeElement === canvas) canvas.blur();
    };
    doc.addEventListener('pointerdown', dismissOutside, true);
    doc.addEventListener('touchstart', dismissOutside, {capture: true, passive: true});
    doc.addEventListener('click', dismissOutside, true);
    dismissDocuments.add(doc);
  }
}

const inspections = new WeakMap();
function inspection(el, series, options, left, right) {
  let state = inspections.get(el);
  if (!state) {
    const readout = document.createElement('div');
    readout.className = 'chart-readout';
    readout.hidden = true;
    el.parentElement.append(readout);
    state = { readout, fraction: 0 };
    inspections.set(el, state);
    el.tabIndex = 0;
    el.title = 'Point at the chart or use the arrow keys to inspect values';
    const show = fraction => {
      if (!state.series.length) return;
      state.fraction = Math.max(0, Math.min(1, fraction));
      const first = state.series[0];
      const index = nearestIndex(first.positions, first.values.length, state.fraction);
      const x = state.options.xTicks?.[index]?.label ??
      (state.options.xLabel === 'Iterations' ? String(index + 1) : (state.options.xMax * index / Math.max(1, first.values.length - 1)).toFixed(3));
      const rows = state.series.map(s => {
        const i = nearestIndex(s.positions, s.values.length, state.fraction);
        const value = s.values[i];
        return s.name + ': ' + (Number.isFinite(value) ? Number(value.toPrecision(5)) : 'Unstable');
      });
      readout.textContent = [state.options.xLabel + ': ' + x, ...rows].join('\n');
      showReadout(el, readout);
    };
    const point = e => {
      const r = el.getBoundingClientRect();
      show((e.clientX - r.left - state.left ) /Math.max(1, state.right - state.left));
    };
    el.addEventListener('pointermove', point);
    el.addEventListener('pointerdown', point);
    el.addEventListener('pointerleave', event => {
      if (event.pointerType === 'mouse') hideReadout(el, readout);
    });
    el.addEventListener('blur', () => hideReadout(el, readout));
    el.addEventListener('keydown', e => {
      if (e.key === 'Escape') {
        hideReadout(el, readout);
        return;
      }
      if (!['ArrowLeft', 'ArrowRight', 'Home', 'End'].includes(e.key)) return;
      e.preventDefault();
      const f = state.series[0];
      if (!f) return;
      const i = nearestIndex(f.positions, f.values.length, state.fraction);
      const j = e.key === 'Home'?0: e.key === 'End'?f.values.length - 1: Math.max(0, Math.min(f.values.length - 1, i + (e.key === 'ArrowRight'?1: -1)));
      show(f.positions?.[j] ?? j / Math.max(1, f.values.length - 1));
    });
    el.addEventListener('focus', () => show(state.fraction));
  }
  Object.assign(state, {series, options, left, right});
  hideReadout(el, state.readout);
}

export function lineChart(el, series, {xLabel = 'Time (s)', xMax = 4, yLabel = '', selected = null, xTicks = null, envelope = false} = {}) {
  const c = surface(el);
  if (!c)return;
  const {ctx, w, h} = c;
  const valid = series.filter(s => s.values?.length);
  const left = 48, right = w - 12, top = 12, bottom = h - 38, span = right - left;
  inspection(el, valid, {xLabel, xMax, xTicks}, left, right);
  if (!valid.length) {
    ctx.fillStyle = '#718096';
    ctx.font = '12px system-ui';
    ctx.textAlign = 'center';
    ctx.fillText('No data to display', w / 2, h / 2);
    return;
  }
  let min = Infinity, max = -Infinity;
  for (const s of valid)for (const v of s.values)if (Number.isFinite(v)) {
    min = Math.min(min, v);
    max = Math.max(max, v);
  }
  if (!Number.isFinite(min))return;
  if (max === min) {
    max += 1;
    min -= 1;
  }
  const padding = (max - min ) *.05;
  min -= padding;
  max += padding;
  const py = v => bottom - (v - min ) /(max - min) * (bottom - top);
  const fmt = v => Math.abs(v) >= 10?v.toFixed(0): Math.abs(v) >= 1?v.toFixed(1): v.toFixed(2);
  ctx.strokeStyle = '#e4e9f1';
  ctx.fillStyle = '#718096';
  ctx.font = '10px system-ui';
  for (let i = 0; i <= 4; i++) {
    const value = max - (max - min ) *i / 4, y = py(value);
    ctx.beginPath();
    ctx.moveTo(left, y);
    ctx.lineTo(right, y);
    ctx.stroke();
    ctx.textAlign = 'right';
    ctx.fillText(fmt(value), left - 6, y + 3);
  }
  const allTicks = xTicks || Array.from({length: 5}, (_, i) => ({
    p: i / 4,
    label: String(xLabel === 'Iterations'?Math.round(1 + (xMax - 1 ) *i / 4): +(xMax * i / 4).toFixed(2))
  }));
  // Dense parameter grids must not overlap tick labels on narrow screens.
  const tickGap = 44;
  const ticks = allTicks.filter((tick, i) => i === 0 || i === allTicks.length - 1 || (tick.p - allTicks[i - 1].p ) *span >= tickGap && (allTicks.at(-1).p - tick.p ) *span >= tickGap);
  for (const [i, tick] of ticks.entries()) {
    const x = left + span * tick.p;
    ctx.beginPath();
    ctx.moveTo(x, top);
    ctx.lineTo(x, bottom);
    ctx.stroke();
    ctx.textAlign = i === 0?'left': i === ticks.length - 1?'right': 'center';
    ctx.fillText(tick.label, x, bottom + 14);
  }
  ctx.textAlign = 'center';
  ctx.fillText(xLabel, (left + right ) /2, h - 5);
  if (yLabel) {
    ctx.save();
    ctx.translate(10, (top + bottom ) /2);
    ctx.rotate(-Math.PI / 2);
    ctx.fillText(yLabel, 0, 0);
    ctx.restore();
  }
  ctx.save();
  ctx.beginPath();
  ctx.rect(left, top, span, bottom - top);
  ctx.clip();
  const ordered = [...valid].sort((a, b) => Number(a.name === selected) - Number(b.name === selected));
  for (const s of ordered) {
    const values = s.values, n = values.length, count = Math.min(n, Math.max(2, Math.floor(span))), path = new Path2D();
    let started = false;
    for (let i = 0; i < count; i++) {
      const a = Math.floor(i * n / count), b = Math.max(a + 1, Math.floor((i + 1 ) *n / count));
      let sum = 0, k = 0, lo = Infinity, hi = -Infinity;
      for (let j = a; j < b; j++)if (Number.isFinite(values[j])) {
        sum += values[j];
        k++;
        lo = Math.min(lo, values[j]);
        hi = Math.max(hi, values[j]);
      }
      if (!k) {
        started = false;
        continue;
      }const x = left + span * (s.positions?.[i] ?? i / Math.max(1, count - 1)), y = py(sum / k);
      if (envelope) {
        path.moveTo(x, py(lo));
        path.lineTo(x, py(hi));
      }else if (!started) {
        path.moveTo(x, y);
        started = true;
      }else path.lineTo(x, y);
    }
    ctx.strokeStyle = s.color || color(s.name);
    ctx.lineWidth = s.name === selected?2: 1.3;
    ctx.globalAlpha = selected && s.name !== selected?.55: 1;
    ctx.stroke(path);
    if (s.points) {
      for (let i = 0; i < n; i++)if (Number.isFinite(values[i])) {
        const x = left + span * (s.positions?.[i] ?? i / Math.max(1, n - 1)), y = py(values[i]);
        ctx.beginPath();
        ctx.arc(x, y, 3, 0, 2 * Math.PI);
        ctx.fillStyle = ctx.strokeStyle;
        ctx.fill();
        if (i === s.bestIndex) {
          ctx.globalAlpha = 1;
          ctx.beginPath();
          ctx.arc(x, y, 6, 0, 2 * Math.PI);
          ctx.strokeStyle = '#17243a';
          ctx.lineWidth = 2;
          ctx.stroke();
          ctx.strokeStyle = s.color || color(s.name);
        }
      }
    }
  }
  ctx.restore();
}
// Hamming-window STFT matching the MATLAB comparison (256 samples, 50 overlap).
export function spectrogram(samples) {
  const n = NOISE.spectrogram_window, hop = n - NOISE.spectrogram_overlap, frames = Math.max(1, 1 + Math.floor((samples.length - n ) /hop)), bins = n / 2 + 1;
  const values = new Float32Array(frames * bins);
  let peak = -Infinity;
  const window = Float64Array.from({length: n}, (_, i) => .54 - .46 * Math.cos(2 * Math.PI * i / (n - 1)));
  const re = new Float64Array(n), im = new Float64Array(n);
  for (let t = 0; t < frames; t++) {
    for (let i = 0; i < n; i++) {
      let j = 0, k = i;
      for (let b = 0; b < Math.log2(n); b++) {
        j = (j << 1 ) |(k & 1);
        k >>= 1;
      }re[j] = (samples[t * hop + i] || 0 ) *window[i];
      im[j] = 0;
    }
    for (let size = 2; size <= n; size *= 2)for (let start = 0; start < n; start += size)for (let k = 0; k < size / 2; k++) {
      const angle = -2 * Math.PI * k / size, c = Math.cos(angle), s = Math.sin(angle), a = start + k, b = a + size / 2;
      const r = re[b] * c - im[b] * s, q = re[b] * s + im[b] * c;
      re[b] = re[a] - r;
      im[b] = im[a] - q;
      re[a] += r;
      im[a] += q;
    }
    for (let k = 0; k < bins; k++) {
      const v = 20 * Math.log10(Math.max(1e-12, Math.hypot(re[k], im[k])));
      values[t * bins + k] = v;
      peak = Math.max(peak, v);
    }
  }
  return {values, frames, bins, peak, duration: samples.length / FS};
}
const palette = [[19, 25, 66], [42, 57, 132], [33, 114, 169], [30, 164, 154], [111, 194, 111], [240, 218, 87]];
function heatColor(t) {
  const v = Math.max(0, Math.min(1, t)) * (palette.length - 1), i = Math.min(palette.length - 2, Math.floor(v)), f = v - i;
  return palette[i].map((x, k) => Math.round(x + (palette[i + 1][k] - x ) *f));
}
const heatInspections = new WeakMap();
export function spectrogramPoint(stft, frame, bin) {
  return {
    time: (frame * (NOISE.spectrogram_window - NOISE.spectrogram_overlap) + (NOISE.spectrogram_window - 1) / 2) / FS,
    frequency: bin * FS / NOISE.spectrogram_window,
    magnitude: stft.values[frame * stft.bins + bin]
  };
}

function inspectHeat(el, stft, width, height) {
  let state = heatInspections.get(el);
  if (!state) {
    const readout = document.createElement('div');
    readout.className = 'chart-readout';
    readout.hidden = true;
    el.parentElement.append(readout);
    state = {readout, frame: 0, bin: 0};
    heatInspections.set(el, state);
    el.tabIndex = 0;
    el.title = 'Point at the spectrogram or use the arrow keys to inspect time and frequency';
    const show = () => {
      if (!state.stft) return;
      const point = spectrogramPoint(state.stft, state.frame, state.bin);
      readout.textContent = point.time.toFixed(3) + ' s · ' + point.frequency.toFixed(1) + ' Hz\n' + point.magnitude.toFixed(1) + ' dB';
      showReadout(el, readout);
    };
    const clamp = (v, max) => Math.max(0, Math.min(max, Math.round(v)));
    const pointer = event => {
      if (!state.stft) return;
      const rect = el.getBoundingClientRect();
      state.frame = clamp((event.clientX - rect.left - 34 ) / Math.max(1, state.width - 44) * (state.stft.frames - 1), state.stft.frames - 1);
      state.bin = clamp((1 - (event.clientY - rect.top - 8 ) /Math.max(1, state.height - 30) ) *(state.stft.bins - 1), state.stft.bins - 1);
      show();
    };
    el.addEventListener('pointermove', pointer);
    el.addEventListener('pointerdown', pointer);
    el.addEventListener('pointerleave', event => {
      if (event.pointerType === 'mouse') hideReadout(el, readout);
    });
    el.addEventListener('blur', () => hideReadout(el, readout));
    el.addEventListener('focus', show);
    el.addEventListener('keydown', e => {
      if (e.key === 'Escape') {
        hideReadout(el, readout);
        return;
      }
      if (!state.stft || !['ArrowLeft', 'ArrowRight', 'ArrowUp', 'ArrowDown'].includes(e.key))return;
      e.preventDefault();
      state.frame = clamp(state.frame + (e.key === 'ArrowRight'?1: e.key === 'ArrowLeft'?-1: 0), state.stft.frames - 1);
      state.bin = clamp(state.bin + (e.key === 'ArrowUp'?1: e.key === 'ArrowDown'?-1: 0), state.stft.bins - 1);
      show();
    });
  }
  Object.assign(state, {stft, width, height});
  state.frame = Math.min(state.frame, Math.max(0, (stft?.frames || 1 ) -1));
  state.bin = Math.min(state.bin, Math.max(0, (stft?.bins || 1 ) -1));
  hideReadout(el, state.readout);
}

export function heatmap(el, stft, peak) {
  const c = surface(el);
  if (!c)return;
  const {ctx, w, h} = c;
  inspectHeat(el, stft, w, h);
  if (!stft) {
    ctx.font = '12px system-ui';
    ctx.fillStyle = '#718096';
    ctx.textAlign = 'center';
    ctx.fillText('No data to display', w / 2, h / 2);
    return;
  }
  const {frames, bins, values} = stft, canvas = document.createElement('canvas');
  canvas.width = frames;
  canvas.height = bins;
  const cc = canvas.getContext('2d'), image = cc.createImageData(frames, bins);
  for (let x = 0; x < frames; x++)for (let y = 0; y < bins; y++) {
    const p = (y * frames + x ) *4, rgb = heatColor((values[x * bins + (bins - 1 - y)] - peak + 80 ) /80);
    image.data[p] = rgb[0];
    image.data[p + 1] = rgb[1];
    image.data[p + 2] = rgb[2];
    image.data[p + 3] = 255;
  }
  cc.putImageData(image, 0, 0);
  ctx.imageSmoothingEnabled = false;
  ctx.drawImage(canvas, 34, 8, w - 44, h - 30);
  ctx.fillStyle = '#718096';
  ctx.font = '10px system-ui';
  ctx.textAlign = 'right';
  ctx.fillText(+(FS / 2000).toFixed(2) + ' kHz', 30, 13);
  ctx.fillText('0', 30, h - 22);
  ctx.textAlign = 'left';
  ctx.fillText('0 s', 34, h - 5);
  ctx.textAlign = 'right';
  ctx.fillText(+(stft.duration).toFixed(2) + ' s', w - 10, h - 5);
}
