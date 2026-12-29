import { CONFIG } from './config.js?v=19';
export const GENERAL = CONFIG.general, SIMULATION = CONFIG.simulation,
  OPTIMIZATION = CONFIG.optimization, NOISE = CONFIG.noise_reduction;
const methods = ['Wiener','LMS','NLMS','RLS','FxLMS','FxNLMS','FxRLS'];
const adaptation = section => Object.freeze(Object.fromEntries(methods.slice(1).map(name =>
  [name, section[name.toLowerCase() + (name.endsWith('RLS') ? '_forgetting_factor' : '_step_size')]])));
const lengths = section => Object.freeze(Object.fromEntries(methods.map(name => [name, section[name.toLowerCase() + '_filter_length']])));
const list = value => Array.isArray(value) ? value : [value];
export const SIM_DEFAULTS = adaptation(SIMULATION), NOISE_DEFAULTS = adaptation(NOISE);
export const SIM_LENGTHS = lengths(SIMULATION), NOISE_LENGTHS = lengths(NOISE);
export const OPT_GRIDS = Object.fromEntries(methods.map(name => [name, {
  lengths: list(OPTIMIZATION[name.toLowerCase() + '_filter_lengths']),
  steps: name.endsWith('LMS') ? list(OPTIMIZATION[name.toLowerCase() + '_step_sizes']) : [],
  factors: name.endsWith('RLS') ? list(OPTIMIZATION[name.toLowerCase() + '_forgetting_factors']) : []
}]));
export const MIN_DEMO_LENGTH = GENERAL.min_filter_length, MAX_DEMO_LENGTH = GENERAL.max_filter_length;
export const MAX_EXPERIMENTS = GENERAL.max_experiments;
export const demoMinLength = (mode, algorithm = '') =>
  mode === 'simulation' || (mode === 'optimization' && algorithm.startsWith('Fx')) ? GENERAL.filtered_analysis_min_length : MIN_DEMO_LENGTH;
export function validDemoLength(value, mode, algorithm) {
  return Number.isInteger(value) && value >= demoMinLength(mode, algorithm) && value <= MAX_DEMO_LENGTH;
}
export function validateDemoLengths(values, mode, algorithm) {
  if (!values.length || values.some(value => !validDemoLength(value, mode, algorithm))) {
    throw Error('Use filter lengths from ' + demoMinLength(mode, algorithm) + ' to ' + MAX_DEMO_LENGTH + ' taps.');
  }
}
export const PARAMETER_NAMES = Object.keys(SIM_DEFAULTS);
export const parameterLabel = name => name.endsWith('RLS') ? 'Forgetting Factor' : 'Step Size';
// Noise Reduction sliders use fixed, practical ranges. The underlying
// algorithms and Simulation retain their wider mathematical bounds.
export function noiseParameterRange(name) {
  return name.endsWith('RLS')
    ? {min: name === 'FxRLS' ? NOISE.fxrls_min_forgetting_factor : NOISE.min_forgetting_factor, max: NOISE.max_forgetting_factor, step: GENERAL.forgetting_factor_increment, digits: 3}
    : {min: NOISE.min_step_size, max: name === 'FxLMS' ? NOISE.fxlms_max_step_size : NOISE.max_step_size, step: GENERAL.step_size_increment, digits: 2};
}
export function noiseParameterValue(name, value) {
  const {min, max, digits} = noiseParameterRange(name);
  if (!Number.isFinite(value) || value < min || value > max) return NOISE_DEFAULTS[name];
  return Number(value.toFixed(digits));
}
export function validParameter(name, value) {
  return Number.isFinite(value) && value > 0 &&
    (!name.endsWith('RLS') || value < 1) &&
    (!name.endsWith('NLMS') || value < 2);
}
export function filterParameters(defaults, values = {}) {
  const result = {...defaults, ...values};
  for (const name of Object.keys(result)) {
    if (!PARAMETER_NAMES.includes(name)) throw Error('Unknown filter parameter: ' + name);
    if (!validParameter(name, result[name])) {
      const range = name.endsWith('RLS') ? 'between 0 and 1 (exclusive)' : name.endsWith('NLMS') ? 'between 0 and 2 (exclusive)' : 'positive and finite';
      throw Error(name + ' ' + parameterLabel(name) + ' must be ' + range + '.');
    }
  }
  return result;
}

// Fail clearly rather than running with invalid configuration values.
for (const [mode, section, defaults, values] of [
  ['simulation', SIMULATION, SIM_DEFAULTS, SIM_LENGTHS],
  ['noise', NOISE, NOISE_DEFAULTS, NOISE_LENGTHS]
]) {
  validateDemoLengths(Object.values(values), mode);
  filterParameters(defaults);
}
for (const name of methods) {
  const grid = OPT_GRIDS[name];
  validateDemoLengths(grid.lengths,'optimization',name);
  if (grid.lengths.length > GENERAL.max_length_candidates || new Set(grid.lengths).size !== grid.lengths.length)
    throw Error('Invalid configured optimization lengths: ' + name);
  const candidates = name.endsWith('LMS') ? grid.steps : name.endsWith('RLS') ? grid.factors : [];
  if ((name !== 'Wiener' && !candidates.length) || candidates.length > GENERAL.max_parameter_candidates ||
      new Set(candidates).size !== candidates.length || candidates.some(v => !validParameter(name,v)))
    throw Error('Invalid configured adaptation candidates: ' + name);
}
if (!Number.isInteger(NOISE.spectrogram_window) || NOISE.spectrogram_window < 2 ||
    (NOISE.spectrogram_window & (NOISE.spectrogram_window - 1)) !== 0 ||
    !Number.isInteger(NOISE.spectrogram_overlap) || NOISE.spectrogram_overlap < 0 ||
    NOISE.spectrogram_overlap >= NOISE.spectrogram_window)
  throw Error('Use a power-of-two spectrogram window and a smaller nonnegative overlap.');
