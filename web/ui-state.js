import { SIM_DEFAULTS, validParameter, noiseParameterValue, validDemoLength } from './parameters.js?v=14';
import { METHODS, DEFAULTS } from './filters.js?v=14';
import { LENGTHS, STEPS, FACTORS } from './analysis.js?v=14';

export const STORAGE_KEY = 'anc-lab-settings-v1';
export const defaultSettings = () => ({
  mode: 'simulation',
  noise: {
    sample: 'speech',
    algorithm: 'Wiener',
    noise: 100,
    length: 10,
    parameters: { ...DEFAULTS },
    signal: 'filtered',
    order: 'default'
  },
  simulation: { iterations: '2000', experiments: '200', lengths: Object.fromEntries(METHODS.map(name => [name, 10])), parameters: {...SIM_DEFAULTS}, order: 'default' },
  optimization: {
    algorithm: 'LMS',
    iterations: '2000',
    experiments: '200',
    lengths: LENGTHS.join(', '),
    steps: STEPS.join(', '),
    factors: FACTORS.join(', ')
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
    if (!validDemoLength(noise.length) || noise.length % 2 !== 0) noise.length = valid.length;
    if (noise.noise < 25 || noise.noise > 150 || noise.noise % 5 !== 0) noise.noise = valid.noise;
    for (const mode of ['noise', 'simulation']) {
      for (const name of Object.keys(DEFAULTS)) {
        const value = saved[mode]?.parameters?.[name];
        if (mode === 'noise') defaults[mode].parameters[name] = noiseParameterValue(name, value);
        else if (validParameter(name, value)) defaults[mode].parameters[name] = value;
      }
    }
    for (const mode of ['noise', 'simulation']) {
      if (!['default', 'asc', 'desc'].includes(defaults[mode].order)) defaults[mode].order = 'default';
    }
    for (const name of METHODS) {
      const length = Number(saved.simulation?.lengths?.[name] ?? saved.simulation?.length);
      if (validDemoLength(length, 'simulation')) defaults.simulation.lengths[name] = length;
    }
    if (!METHODS.includes(defaults.optimization.algorithm)) defaults.optimization.algorithm = 'LMS';
    for (const mode of ['simulation','optimization']) {
      const current = defaults[mode];
      const count = Number(current.iterations), runs = Number(current.experiments);
      if (!Number.isInteger(count) || count < 100 || count > 10000) current.iterations = '2000';
      if (!Number.isInteger(runs) || runs < 1 || runs > 200) current.experiments = '200';
    }
    const parse = text => text.trim().replace(/^\[|\]$/g, '').trim().split(/[,\s]+/).map(Number);
    const lengths = parse(defaults.optimization.lengths);
    if (lengths.length > 8 || new Set(lengths).size !== lengths.length || lengths.some(value => !validDemoLength(value, 'optimization', defaults.optimization.algorithm))) defaults.optimization.lengths = LENGTHS.join(', ');
    const opt = defaults.optimization;
    const steps = parse(opt.steps), factors = parse(opt.factors);
    const stepMethod = opt.algorithm.endsWith('LMS') ? opt.algorithm : 'LMS';
    if (steps.length > 12 || new Set(steps).size !== steps.length || steps.some(v => !validParameter(stepMethod, v))) opt.steps = STEPS.join(', ');
    if (factors.length > 12 || new Set(factors).size !== factors.length || factors.some(v => !validParameter('RLS', v))) opt.factors = FACTORS.join(', ');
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

export function rankOrder(results, order) {
  if (order === 'default') return [...METHODS];
  const valid = name => !results[name].error && Number.isFinite(results[name].mse);
  return [...METHODS].sort((a, b) => {
    if (valid(a) !== valid(b)) return valid(a) ? -1 : 1;
    if (!valid(a)) return 0;
    return (order === 'asc' ? 1 : -1 ) * (results[a].mse - results[b].mse);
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
