import { SIM_DEFAULTS, validParameter, noiseParameterValue, validDemoLength, MAX_EXPERIMENTS, GENERAL, SIMULATION, OPTIMIZATION, NOISE, SIM_LENGTHS, NOISE_LENGTHS, OPT_GRIDS } from './parameters.js?v=17';
import { METHODS, DEFAULTS } from './filters.js?v=17';
import { LENGTHS } from './analysis.js?v=17';

export const STORAGE_KEY = 'anc-lab-settings-v1';
export const defaultSettings = () => ({
  mode: 'simulation',
  noise: {
    sample: NOISE.speech_sample,
    algorithm: NOISE.selected_algorithm,
    noise: NOISE.noise_intensity,
    length: NOISE_LENGTHS[NOISE.selected_algorithm],
    lengths: {...NOISE_LENGTHS},
    parameters: { ...DEFAULTS },
    signal: NOISE.web_playback_signal,
    order: 'default', sortColumn: 'mse'
  },
  simulation: { iterations: String(SIMULATION.iterations), experiments: String(SIMULATION.experiments), lengths: {...SIM_LENGTHS}, parameters: {...SIM_DEFAULTS}, order: 'default', sortColumn: 'mse' },
  optimization: {
    algorithm: OPTIMIZATION.algorithm,
    iterations: String(OPTIMIZATION.iterations),
    experiments: String(OPTIMIZATION.experiments),
    grids: Object.fromEntries(METHODS.map(name => [name, Object.fromEntries(Object.entries(OPT_GRIDS[name]).map(([key,v]) => [key,v.join(', ')]))])),
    lengths: LENGTHS.join(', '),
    steps: OPT_GRIDS[OPTIMIZATION.algorithm].steps.join(', '),
    factors: OPT_GRIDS[OPTIMIZATION.algorithm].factors.join(', '), order: 'default', sortColumn: 'length'
  }
});

export function loadSettings(storage) {
  const defaults = defaultSettings();
  try {
    const saved = JSON.parse(storage.getItem(STORAGE_KEY));
    if (!saved || typeof saved !== 'object') return defaults;
    for (const mode of ['noise', 'simulation', 'optimization']) {
      const source = saved[mode];
      if (!source || typeof source !== 'object') continue;
      for (const key of Object.keys(defaults[mode])) {
        if (key !== 'parameters' && !(mode === 'simulation' && key === 'lengths') && typeof source[key] === typeof defaults[mode][key]) {
          defaults[mode][key] = source[key];
        }
      }
    }
    const noise = defaults.noise;
    const valid = defaultSettings().noise;
    if (!['speech', 'rec'].includes(noise.sample)) noise.sample = valid.sample;
    if (!METHODS.includes(noise.algorithm)) noise.algorithm = valid.algorithm;
    if (!['clean', 'noise', 'noisy', 'filtered'].includes(noise.signal)) noise.signal = valid.signal;
    if (!validDemoLength(noise.length) || (noise.length - GENERAL.min_filter_length) % NOISE.filter_length_increment !== 0) noise.length = valid.length;
    if (noise.noise < NOISE.min_noise_intensity || noise.noise > NOISE.max_noise_intensity || (noise.noise - NOISE.min_noise_intensity) % NOISE.noise_intensity_increment !== 0) noise.noise = valid.noise;
    for (const mode of ['noise', 'simulation']) {
      for (const name of Object.keys(DEFAULTS)) {
        const value = saved[mode]?.parameters?.[name];
        if (mode === 'noise') defaults[mode].parameters[name] = noiseParameterValue(name, value);
        else if (validParameter(name, value)) defaults[mode].parameters[name] = value;
      }
    }
    for (const mode of ['noise', 'simulation', 'optimization']) {
      const current = defaults[mode];
      if (!['default', 'asc', 'desc'].includes(current.order)) current.order = 'default';
      const allowed = mode === 'simulation' ? ['method', 'length', 'step', 'factor', 'mse'] :
        mode === 'noise' ? ['method', 'length', 'step', 'factor', 'mse'] : ['length', 'mse'];
      if (!allowed.includes(current.sortColumn) &&
          !(mode === 'optimization' && /^candidate:[0-9.]+$/.test(current.sortColumn))) {
        current.sortColumn = allowed.at(-1);
        current.order = 'default';
      }
    }
    noise.lengths = {...valid.lengths};
    for (const name of METHODS) {
      const length = Number(saved.noise?.lengths?.[name] ?? saved.noise?.length);
      if (validDemoLength(length) && (length - GENERAL.min_filter_length) % NOISE.filter_length_increment === 0) noise.lengths[name] = length;
    }
    for (const name of METHODS) {
      const length = Number(saved.simulation?.lengths?.[name] ?? saved.simulation?.length);
      if (validDemoLength(length, 'simulation')) defaults.simulation.lengths[name] = length;
    }
    if (!METHODS.includes(defaults.optimization.algorithm)) defaults.optimization.algorithm = OPTIMIZATION.algorithm;
    for (const mode of ['simulation','optimization']) {
      const current = defaults[mode];
      const count = Number(current.iterations), runs = Number(current.experiments);
      if (!Number.isInteger(count) || count < GENERAL.min_iterations || count > GENERAL.max_iterations) current.iterations = defaultSettings()[mode].iterations;
      if (!Number.isInteger(runs) || runs < 1 || runs > MAX_EXPERIMENTS) current.experiments = defaultSettings()[mode].experiments;
    }
    const parse = text => typeof text === 'string' && text.trim() ? text.trim().replace(/^\[|\]$/g, '').trim().split(/[,\s]+/).map(Number) : [];
    const opt = defaults.optimization;
    const validGrids = defaultSettings().optimization.grids;
    opt.grids = validGrids;
    for (const name of METHODS) {
      const source = saved.optimization?.grids?.[name];
      const active = name === opt.algorithm ? saved.optimization : null;
      for (const key of ['lengths','steps','factors']) {
        if (key === 'steps' && !name.endsWith('LMS') || key === 'factors' && !name.endsWith('RLS')) continue;
        const text = active?.[key] ?? source?.[key];
        const values = parse(text);
        const limit = key === 'lengths' ? GENERAL.max_length_candidates : GENERAL.max_parameter_candidates;
        if (values.length && values.length <= limit && new Set(values).size === values.length &&
            values.every(v => key === 'lengths' ? validDemoLength(v, 'optimization', name) : validParameter(name, v))) opt.grids[name][key] = text;
      }
    }
    Object.assign(opt, opt.grids[opt.algorithm]);
    if (['noise', 'simulation', 'optimization'].includes(saved.mode)) defaults.mode = saved.mode;
    return defaults;
  } catch {
    return defaults;
  }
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
