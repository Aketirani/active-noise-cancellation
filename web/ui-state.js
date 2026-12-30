import { SIM_DEFAULTS, NOISE_DEFAULTS, SIMULATION, OPTIMIZATION, NOISE, SIM_LENGTHS, NOISE_LENGTHS, OPT_GRIDS } from './parameters.js?v=21';
import { METHODS } from './filters.js?v=21';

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
  const values = text.trim().replace(/^\[(.*)\]$/, '$1').trim().split(/\s*,\s*|\s+/);
  const number = /^[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?$/;
  return values.every(v => number.test(v) && Number.isFinite(Number(v))) ? values.map(Number) : [];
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
