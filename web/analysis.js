import { METHODS, adaptive, estimateSecondaryPath, fir, gaussian, power, wiener } from './filters.js?v=24';

import { SIM_DEFAULTS, filterParameters, validParameter, validateDemoLengths, MAX_EXPERIMENTS, GENERAL, SIMULATION, OPTIMIZATION, SIM_LENGTHS, OPT_GRIDS } from './parameters.js?v=24';
export const USES_STEP = name => name.endsWith('LMS');
export const USES_FACTOR = name => name.endsWith('RLS');
const zeros = n => new Float64Array(n);
const seed = (trial, offset) => (GENERAL.web_seed + Math.imul(trial + 1, 2654435761) + offset ) >>>0;
function trialSignals(path, T, i) {
  const x = gaussian(T, seed(i, 0)), d = fir(path, x), wn = gaussian(T, seed(i, 13579));
  return {x, d, wn};
}
function output(name, x, d, L, param, sw, shw, delta = SIMULATION.nlms_regularization) {
  return name === 'Wiener'?wiener(x, d, L): adaptive(name, x, d, L, param, sw, shw, delta).out;
}
function validate(T, N, L, mode, algorithm) {
  validateDemoLengths([L], mode, algorithm);
  if (!Number.isInteger(T) || T < GENERAL.min_iterations || T > GENERAL.max_iterations ||
      !Number.isInteger(N) || N < 1 || N > MAX_EXPERIMENTS || L > T)
    throw Error('Use ' + GENERAL.min_iterations + '–' + GENERAL.max_iterations.toLocaleString('en-US') +
      ' iterations, 1–' + MAX_EXPERIMENTS + ' experiments, and no more taps than iterations.');
}
function residual(d, y) {
  return Float64Array.from(d, (v, i) => v - y[i]);
}
export function simulation(path, {iterations: T = SIMULATION.iterations, experiments: N = SIMULATION.experiments, length: L, lengths = {}, parameters = SIM_DEFAULTS} = {}, progress = () => {}) {
  if (Object.keys(lengths).some(name => !METHODS.includes(name))) throw Error("Unknown simulation algorithm.");
  lengths = Object.fromEntries(METHODS.map(name => [name, lengths[name] ?? L ?? SIM_LENGTHS[name]]));
  for (const name of METHODS) validate(T, N, lengths[name], 'simulation', name);
  parameters = filterParameters(SIM_DEFAULTS, parameters);
  const sw = Float64Array.from(path, v => v * GENERAL.secondary_path_scale), results = Object.fromEntries(METHODS.map(m => [m, {curve: zeros(T), residual: zeros(T), mse: null}]));
  for (let i = 0; i < N; i++) {
    const {x, d, wn} = trialSignals(path, T, i), estimates = new Map();
    for (const name of METHODS) {
      const r = results[name];
      if (r.error)continue;
      try{
        const length = lengths[name];
        if (name.startsWith('Fx') && !estimates.has(length)) estimates.set(length, estimateSecondaryPath(sw, wn, length));
        const secondary = name.startsWith('Fx') ? estimates.get(length) : {};
        if (secondary.error) throw Error(secondary.error);
        const e = residual(d, output(name, x, d, length, parameters[name], sw, secondary.weights));
        for (let n = 0; n < T; n++)r.curve[n] += e[n] * e[n] / N;
        r.residual = e;
      }catch (err) {
        r.error = err.message;
      }
    }
    if (Math.floor(5 * (i + 1) / N) > Math.floor(5 * i / N))progress(i + 1, N);
  }
  for (const name of METHODS) {
    const r = results[name];
    if (r.error)continue;
    const tail = r.curve.slice(Math.max(0, T - SIMULATION.mse_tail_samples));
    r.mse = tail.reduce((sum, v) => sum + v, 0) / tail.length;
    if (!Number.isFinite(r.mse)) {
      r.mse = null;
      r.error = 'Non-finite simulation results.';
      continue;
    }
    r.performance = Float64Array.from(r.curve, v => 10 * Math.log10(Math.max(v, 1e-20)));
  }
  return {iterations: T, experiments: N, lengths, parameters, results};
}
export function optimization(path, {iterations: T = OPTIMIZATION.iterations, experiments: N = OPTIMIZATION.experiments, algorithm = OPTIMIZATION.algorithm, lengths = OPT_GRIDS[algorithm]?.lengths ?? [], steps = OPT_GRIDS[algorithm]?.steps ?? [], factors = OPT_GRIDS[algorithm]?.factors ?? []} = {}, progress = () => {}) {
  if (!METHODS.includes(algorithm) || !lengths.length || lengths.length > GENERAL.max_length_candidates || new Set(lengths).size !== lengths.length)throw Error('Choose an algorithm and 1–' + GENERAL.max_length_candidates + ' distinct filter lengths.');
  for (const L of lengths)validate(T, N, L, 'optimization', algorithm);
  const usesStep = USES_STEP(algorithm), usesFactor = USES_FACTOR(algorithm);
  if (usesStep && (!steps.length || steps.length > GENERAL.max_parameter_candidates || new Set(steps).size !== steps.length || steps.some(v => !validParameter(algorithm, v))))throw Error('Use 1–' + GENERAL.max_parameter_candidates + ' distinct positive step sizes (less than 2 for normalized LMS).');
  if (usesFactor && (!factors.length || factors.length > GENERAL.max_parameter_candidates || new Set(factors).size !== factors.length || factors.some(v => !validParameter(algorithm, v))))throw Error('Use 1–' + GENERAL.max_parameter_candidates + ' distinct forgetting factors between 0 and 1 (exclusive).');
  const candidates = [], sw = Float64Array.from(path, v => v * GENERAL.secondary_path_scale);
  const grid = usesStep ? steps : usesFactor ? factors : [null], total = lengths.length * N;
  let completed = 0, best = null;
  for (const L of lengths) {
    // All candidates share the same trial signals and secondary path.
    const rows = grid.map(value => ({
      length: L, step: usesStep ? value : null, factor: usesFactor ? value : null, mse: 0, error: null
    }));
    for (let i = 0; i < N; i++) {
      const {x, d, wn} = trialSignals(path, T, i);
      const secondary = algorithm.startsWith('Fx') ? estimateSecondaryPath(sw, wn, L) : {};
      for (const row of rows) {
        if (row.error) continue;
        try {
          if (secondary.error) throw Error(secondary.error);
          const e = residual(d, output(algorithm, x, d, L, row.step ?? row.factor, sw, secondary.weights, OPTIMIZATION.nlms_regularization));
          row.mse += power(e) / N;
          if (!Number.isFinite(row.mse)) throw Error('Non-finite error.');
        } catch (err) {
          row.error = err.message;
          row.mse = null;
        }
      }
      completed++;
      if (Math.floor(100 * completed / total) > Math.floor(100 * (completed - 1) / total)) progress(completed, total);
    }
    for (const row of rows) {
      candidates.push(row);
      if (!row.error && (!best || row.mse < best.mse)) best = row;
    }
  }
  if (!best)throw Error(usesStep ? 'All parameter combinations were unstable. Try shorter filter lengths or lower step sizes.' : usesFactor ? 'All parameter combinations were unstable. Try forgetting factors closer to 1 or different filter lengths.' : 'All parameter combinations were unstable. Try different filter lengths.');
  return {algorithm, iterations: T, experiments: N, lengths, steps: usesStep ? steps : [], factors: usesFactor ? factors : [], candidates, best};
}
