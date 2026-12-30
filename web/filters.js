import { METHODS, NOISE_DEFAULTS, filterParameters, GENERAL, NOISE, NOISE_LENGTHS, validateDemoLengths, validNoiseIntensity, validNoiseParameter } from './parameters.js?v=25';
export const FS = GENERAL.sample_rate;
export { METHODS };
export const DEFAULTS = NOISE_DEFAULTS;
const zeros = n => new Float64Array(n);
const push = (v, x) => {
  v.copyWithin(1, 0, v.length - 1);
  v[0] = x;
};
const dot = (a, b) => {
  let sum = 0;
  for (let i = 0; i < a.length; i++) sum += a[i] * b[i];
  return sum;
};
export const power = x => dot(x, x) / x.length;
const db = x => 10 * Math.log10(Math.max(1e-20, x));

export function fir(w, x) {
  const y = zeros(x.length);
  for (let n = 0; n < x.length; n++)
  for (let k = 0; k < w.length && k <= n; k++) y[n] += w[k] * x[n - k];
  return y;
}

// Deterministic excitation for the secondary-path LMS identification.
export function gaussian(n, seed = GENERAL.web_seed) {
  let state = seed >>> 0;
  const uniform = () => {
    state = (Math.imul(state, 1664525) + 1013904223 ) >>> 0;
    return (state + .5 ) / 4294967296;
  };
  return Float64Array.from({ length: n }, () => Math.sqrt(-2 * Math.log(uniform())) * Math.cos(2 * Math.PI * uniform()));
}

// Same delay lines and update equations as src/filters/*.m.
export function adaptive(method, x, d, length, parameter, sw, shw, regularization = NOISE[method.toLowerCase() + '_regularization']) {
  const L = length, out = zeros(x.length), w = zeros(L), xv = zeros(L);
  const filtered = method.startsWith('Fx'), recursive = method.endsWith('RLS'), normalized = method.endsWith('NLMS');
  const sx = filtered ? zeros(sw.length) : null, shx = filtered ? zeros(L) : null, shy = filtered ? zeros(L) : null;
  const p = recursive ? zeros(L * L) : null, z = recursive ? zeros(L) : null, row = recursive ? zeros(L) : null;
  if (recursive) for (let k = 0; k < L; k++) p[k * L + k] = 1 / regularization;
  for (let n = 0; n < x.length; n++) {
    push(xv, x[n]);
    const y = dot(w, xv);
    if (filtered) {
      push(sx, y);
      out[n] = dot(sw, sx);
      push(shx, x[n]);
      push(shy, dot(shw, shx));
    } else out[n] = y;
    const v = filtered ? shy : xv, e = d[n] - out[n];
    if (recursive) {
      for (let i = 0; i < L; i++) {
        let a = 0, b = 0;
        for (let j = 0; j < L; j++) {
          a += p[i * L + j] * v[j];
          b += v[j] * p[j * L + i];
        }
        z[i] = a;
        row[i] = b;
      }
      const denominator = parameter + dot(v, z);
      for (let i = 0; i < L; i++) {
        const gain = z[i] / denominator;
        w[i] += gain * e;
        for (let j = 0; j < L; j++) p[i * L + j] = (p[i * L + j] - gain * row[j] ) /parameter;
      }
    } else {
      const rate = normalized ? parameter / (regularization + dot(v, v)) : parameter;
      for (let i = 0; i < L; i++) w[i] += rate * e * v[i];
    }
    if (!Number.isFinite(out[n]) || Math.abs(out[n]) > GENERAL.max_filter_output) throw Error(method + ' became unstable for the selected parameters.');
  }
  return {out, w};
}

// Keep MATLAB's identification settings. A failed estimate must not prevent
// the four algorithms that do not use the secondary path from running.
export function estimateSecondaryPath(sw, wn, length) {
  try {
    const {w} = adaptive('LMS', wn, fir(sw, wn), length, GENERAL.secondary_path_step_size);
    if (!w.every(Number.isFinite)) throw Error('Non-finite secondary path.');
    return {weights: w};
  } catch {
    return { error: 'Secondary-path identification became unstable. Try a shorter filter length.' };
  }
}

function solve(matrix, vector) {
  const n = vector.length, scale = Math.max(...matrix.map(row => Math.abs(row[0])));
  const a = matrix.map((row, i) => [...row, vector[i]]);
  for (let i = 0; i < n; i++) {
    let p = i;
    for (let j = i + 1; j < n; j++) if (Math.abs(a[j][i]) > Math.abs(a[p][i])) p = j;
    [a[i], a[p]] = [a[p], a[i]];
    if (Math.abs(a[i][i]) < Number.EPSILON * scale) throw Error('Wiener correlation matrix is singular.');
    for (let j = i + 1; j < n; j++) {
      const f = a[j][i] / a[i][i];
      for (let k = i; k <= n; k++)a[j][k] -= f * a[i][k];
    }
  }
  const w = zeros(n);
  for (let i = n - 1; i >= 0; i--) {
    let s = a[i][n];
    for (let j = i + 1; j < n; j++)s -= a[i][j] * w[j];
    w[i] = s / a[i][i];
  }
  return w;
}
export function wiener(x, d, L) {
  const rxx = zeros(L), rdx = zeros(L);
  for (let k = 0; k < L; k++) {
    for (let n = k; n < x.length; n++) {
      rxx[k] += x[n] * x[n - k];
      rdx[k] += d[n] * x[n - k];
    }
    rxx[k] /= x.length;
    rdx[k] /= x.length;
  }
  if (rxx[0] === 0) return zeros(x.length);
  const out = fir(solve(Array.from({length: L}, (_, i) => Array.from({length: L}, (_, j) => rxx[Math.abs(j - i)])), rdx), x);
  if (out.some(v => !Number.isFinite(v) || Math.abs(v) > GENERAL.max_filter_output))
    throw Error('Wiener became unstable for the selected parameters.');
  return out;
}
export function movingMse(x, window = NOISE.moving_average_samples) {
  const out = zeros(x.length), half = Math.floor(window / 2), prefix = zeros(x.length + 1);
  for (let i = 0; i < x.length; i++)prefix[i + 1] = prefix[i] + x[i] * x[i];
  for (let i = 0; i < x.length; i++) {
    const a = Math.max(0, i - half), b = Math.min(x.length, i + window - half);
    out[i] = db((prefix[b] - prefix[a] ) /(b - a));
  }
  return out;
}
export function experiment(s, reference, pw, {length, lengths = {}, noise = NOISE.noise_intensity / 100, parameters = DEFAULTS} = {}) {
  parameters = filterParameters(DEFAULTS, parameters);
  // MATLAB uses the common length when the two input signals differ.
  const T = Math.min(s.length, reference.length);
  s = s.slice(0, T);
  reference = reference.slice(0, T);
  if (!validNoiseIntensity(Math.round(noise * 100)) || Math.abs(noise * 100 - Math.round(noise * 100)) > 1e-8 ||
      Object.entries(parameters).some(([name, value]) => !validNoiseParameter(name, value)))
    throw Error('Noise settings must match the configured limits and increments.');
  const x = Float64Array.from(reference, v => v * noise), fx = fir(pw, x), d = Float64Array.from(s, (v, i) => v + fx[i]);
  const sw = Float64Array.from(pw, v => v * GENERAL.secondary_path_scale), wn = gaussian(s.length);
  if (Object.keys(lengths).some(name => !METHODS.includes(name))) throw Error("Unknown noise algorithm.");
  lengths = Object.fromEntries(METHODS.map(name => [name, lengths[name] ?? length ?? NOISE_LENGTHS[name]]));
  validateDemoLengths(Object.values(lengths), 'noise');
  if (Object.values(lengths).some(v => v > T) || T < 2) throw Error('Signals must contain at least as many samples as filter taps.');
  const estimates = new Map();
  const noisePower = Math.max(power(fx), 1e-20);
  const speechPower = Math.max(power(s), 1e-20), results = {};
  for (const name of METHODS) {
    try {
      const length = lengths[name];
      if (name.startsWith('Fx') && !estimates.has(length)) estimates.set(length, estimateSecondaryPath(sw, wn, length));
      const secondary = estimates.get(length) ?? {};
      if (name.startsWith('Fx') && secondary.error) throw Error(secondary.error);
      const out = name === 'Wiener'?wiener(x, d, length): adaptive(name, x, d, length, parameters[name], sw, secondary.weights).out;
      const residual = Float64Array.from(fx, (v, i) => v - out[i]), filtered = Float64Array.from(d, (v, i) => v - out[i]);
      const mse = power(residual);
      if (!Number.isFinite(mse)) throw Error('Non-finite residual error.');
      results[name] = {
        filtered,
        residual,
        mse,
        snr: db(speechPower / Math.max(mse, 1e-20)),
        reduction: db(noisePower / Math.max(mse, 1e-20)),
        convergence: movingMse(residual)
      };
    } catch (e) {
      results[name] = {error: e.message};
    }
  }
  let peak = 0;
  for (const signal of [s, fx, d, ...Object.values(results).filter(r => !r.error).map(r => r.filtered)])
  for (const v of signal) peak = Math.max(peak, Math.abs(v));
  return {
    clean: s,
    noise: fx,
    noisy: d,
    inputSNR: db(speechPower / noisePower),
    inputMSE: noisePower,
    gain: Math.min(4, .9 / Math.max(peak, 1e-10)),
    lengths, parameters, results
  };
}

// Read MATLAB v5 numeric column vectors (uncompressed or zlib-compressed).
export async function readMat(buffer) {
  const outer = new DataView(buffer);
  if (outer.getUint8(126) !== 73 || outer.getUint8(127) !== 77) throw Error('Unsupported MAT byte order.');
  function element(view, pos) {
    if (pos + 8 > view.byteLength) throw Error('Incomplete MAT element.');
    const tag = view.getUint32(pos, true), small = tag >>> 16;
    const type = small?tag & 65535: tag, size = small || view.getUint32(pos + 4, true), start = pos + (small?4: 8);
    if (start + size > view.byteLength) throw Error('Incomplete MAT payload.');
    return {type, size, start, next: small?pos + 8: start + Math.ceil(size / 8) * 8};
  }
  async function find(view, start) {
    for (let pos = start; pos + 8 <= view.byteLength; ) {
      const e = element(view, pos);
      if (e.type === 15) {
        const data = new Uint8Array(view.buffer, view.byteOffset + e.start, e.size);
        const inflated = await new Response(new Blob([data]).stream().pipeThrough(new DecompressionStream('deflate'))).arrayBuffer();
        return find(new DataView(inflated), 0);
      }
      if (e.type === 14) {
        let offset = e.start;
        for (let i = 0; i < 3; i++)offset = element(view, offset).next;
        // flags, dimensions, name
        const real = element(view, offset);
        if (real.type !== 9 || real.size % 8 !== 0) throw Error('Expected MATLAB double vector.');
        return Float64Array.from({length: real.size / 8}, (_, i) => view.getFloat64(real.start + 8 * i, true));
      }
      pos = e.next;
    }
    throw Error('No numeric signal found in MAT file.');
  }
  return find(outer, 128);
}
