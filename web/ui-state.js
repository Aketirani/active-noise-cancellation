import { SIM_DEFAULTS, NOISE_DEFAULTS, validParameter, noiseParameterValue, validDemoLength, MAX_EXPERIMENTS, GENERAL, SIMULATION, OPTIMIZATION, NOISE, SIM_LENGTHS, NOISE_LENGTHS, OPT_GRIDS } from './parameters.js?v=18';
import { METHODS } from './filters.js?v=18';

export const STORAGE_KEY = 'anc-lab-settings-v1';
export const defaultSettings = () => ({
  mode: 'simulation',
  noise: {
    sample: NOISE.speech_sample,
    algorithm: NOISE.selected_algorithm,
    noise: NOISE.noise_intensity,
    lengths: {...NOISE_LENGTHS},
    parameters: {...NOISE_DEFAULTS},
    signal: NOISE.web_playback_signal,
    order: 'default', sortColumn: 'mse'
  },
  simulation: {
    iterations: String(SIMULATION.iterations), experiments: String(SIMULATION.experiments),
    lengths: {...SIM_LENGTHS}, parameters: {...SIM_DEFAULTS}, order: 'default', sortColumn: 'mse'
  },
  optimization: {
    algorithm: OPTIMIZATION.algorithm,
    iterations: String(OPTIMIZATION.iterations), experiments: String(OPTIMIZATION.experiments),
    grids: Object.fromEntries(METHODS.map(name => [name, Object.fromEntries(
      Object.entries(OPT_GRIDS[name]).map(([key, values]) => [key, values.join(', ')]))])),
    order: 'default', sortColumn: 'length'
  }
});

export function parseList(text) {
  if (typeof text !== 'string') return [];
  const values = text.trim().replace(/^\[|\]$/g, '').trim().split(/[,\s]+/);
  return values.some(v => !v) ? [] : values.map(Number);
}

export function loadSettings(storage) {
  const settings = defaultSettings();
  let saved;
  try { saved = JSON.parse(storage.getItem(STORAGE_KEY)); }
  catch { return settings; }
  if (!saved) return settings;

  const modes = ['simulation', 'optimization', 'noise'];
  if (modes.includes(saved.mode)) settings.mode = saved.mode;
  for (const mode of modes) {
    const current = settings[mode], source = saved[mode] || {};
    const allowed = mode === 'optimization' ? ['length', 'mse'] : ['method', 'length', 'step', 'factor', 'mse'];
    if (['default','asc','desc'].includes(source.order) &&
        (allowed.includes(source.sortColumn) || (mode === 'optimization' && /^candidate:[0-9.]+$/.test(source.sortColumn)))) {
      current.order = source.order;
      current.sortColumn = source.sortColumn;
    }
    if (mode !== 'noise') {
      for (const [key, min, max] of [
        ['iterations', GENERAL.min_iterations, GENERAL.max_iterations], ['experiments', 1, MAX_EXPERIMENTS]
      ]) {
        const value = Number(source[key]);
        if (Number.isInteger(value) && value >= min && value <= max) current[key] = String(value);
      }
    }
    if (mode !== 'optimization') {
      for (const method of METHODS) {
        const length = source.lengths?.[method];
        if (validDemoLength(length, mode) && (mode !== 'noise' || (length-GENERAL.min_filter_length)%NOISE.filter_length_increment === 0))
          current.lengths[method] = length;
        if (method === 'Wiener') continue;
        const value = source.parameters?.[method];
        if (mode === 'noise') current.parameters[method] = noiseParameterValue(method, value);
        else if (validParameter(method, value)) current.parameters[method] = value;
      }
    }
  }

  const noise = settings.noise, n = saved.noise || {};
  if (['speech','rec'].includes(n.sample)) noise.sample = n.sample;
  if (METHODS.includes(n.algorithm)) noise.algorithm = n.algorithm;
  if (['clean','noise','noisy','filtered'].includes(n.signal)) noise.signal = n.signal;
  if (Number.isFinite(n.noise) && n.noise >= NOISE.min_noise_intensity && n.noise <= NOISE.max_noise_intensity &&
      (n.noise-NOISE.min_noise_intensity)%NOISE.noise_intensity_increment === 0) noise.noise = n.noise;

  const opt = settings.optimization, o = saved.optimization || {};
  if (METHODS.includes(o.algorithm)) opt.algorithm = o.algorithm;
  for (const name of METHODS) {
    for (const key of ['lengths','steps','factors']) {
      if ((key === 'steps' && !name.endsWith('LMS')) || (key === 'factors' && !name.endsWith('RLS'))) continue;
      const text = o.grids?.[name]?.[key], values = parseList(text);
      const limit = key === 'lengths' ? GENERAL.max_length_candidates : GENERAL.max_parameter_candidates;
      if (values.length && values.length <= limit && new Set(values).size === values.length &&
          values.every(v => key === 'lengths' ? validDemoLength(v, 'optimization', name) : validParameter(name, v)))
        opt.grids[name][key] = text;
    }
  }
  return settings;
}

export function saveSettings(storage, settings) {
  try {
    storage.setItem(STORAGE_KEY, JSON.stringify(settings));
  }
  catch { /* Private browsing and disabled storage must not break experiments. */ }
}

// Sort unformatted values without mutating the original result order.
export function sortResultRows(rows, order, value) {
  if (order === 'default') return [...rows];
  const present = v => typeof v === 'number' ? Number.isFinite(v) : typeof v === 'string' && v.trim() !== '';
  const direction = order === 'asc' ? 1 : -1;
  return [...rows].sort((a, b) => {
    const x = value(a), y = value(b);
    if (present(x) !== present(y)) return present(x) ? -1 : 1;
    if (!present(x)) return 0;
    return direction * (typeof x === 'number' && typeof y === 'number' ? x - y :
      String(x).localeCompare(String(y), 'en', { sensitivity: 'base' }));
  });
}
export function rankOrder(results, order, column = 'mse', metadata = null) {
  return sortResultRows(METHODS, order, name => {
    const r = results[name];
    if (r.error || !Number.isFinite(r.mse)) return null;
    switch (column) {
      case 'method': return name;
      case 'length': return metadata?.lengths[name];
      case 'step': return name.endsWith('LMS') ? metadata?.parameters[name] : null;
      case 'factor': return name.endsWith('RLS') ? metadata?.parameters[name] : null;
      default: return r.mse;
    }
  });
}

// Rapid changes replace pending work rather than accumulating stale requests.
export function createLatestTask(start, cancel, delay = 180, clock = globalThis) {
  let timer, revision = 0;
  const invalidate = () => {
    clock.clearTimeout(timer);
    timer = undefined;
    cancel();
    return ++revision;
  };
  return {
    schedule(immediate = false) {
      const id = invalidate();
      if (immediate) start(id);
      else timer = clock.setTimeout(() => {
        timer = undefined;
        start(id);
      }, delay);
      return id;
    },
    cancel: invalidate,
    current: id => id === revision
  };
}
