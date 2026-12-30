import { CONFIG } from './config.js?v=25';
export const GENERAL = CONFIG.general, SIMULATION = CONFIG.simulation,
  OPTIMIZATION = CONFIG.optimization, NOISE = CONFIG.noise_reduction;
export const METHODS = ['Wiener', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'];
const adaptation = section => Object.freeze(Object.fromEntries(METHODS.slice(1).map(name =>
  [name, section[name.toLowerCase() + (name.endsWith('RLS') ? '_forgetting_factor' : '_step_size')]])));
const lengths = section => Object.freeze(Object.fromEntries(METHODS.map(name => [name, section[name.toLowerCase() + '_filter_length']])));
const list = value => Array.isArray(value) ? value : [value];
export const SIM_DEFAULTS = adaptation(SIMULATION), NOISE_DEFAULTS = adaptation(NOISE);
export const SIM_LENGTHS = lengths(SIMULATION), NOISE_LENGTHS = lengths(NOISE);
export const OPT_GRIDS = Object.fromEntries(METHODS.map(name => [name, {
  lengths: list(OPTIMIZATION[name.toLowerCase() + '_filter_lengths']),
  steps: name.endsWith('LMS') ? list(OPTIMIZATION[name.toLowerCase() + '_step_sizes']) : [],
  factors: name.endsWith('RLS') ? list(OPTIMIZATION[name.toLowerCase() + '_forgetting_factors']) : []
}]));
export const MIN_DEMO_LENGTH = GENERAL.min_filter_length, MAX_DEMO_LENGTH = GENERAL.max_filter_length;
export const MAX_EXPERIMENTS = GENERAL.max_experiments;
export const demoMinLength = (mode, algorithm = '') =>
  mode !== 'noise' && algorithm.startsWith('Fx') ? GENERAL.filtered_analysis_min_length : MIN_DEMO_LENGTH;
// Match the MATLAB GUI's inclusive bounds and tolerance for slider increments.
function onGrid(value, min, max, step) {
  const ticks = (value - min) / step;
  return Number.isFinite(value) && value >= min && value <= max &&
    step > 0 && Math.abs(ticks - Math.round(ticks)) < 1e-8;
}
export function validDemoLength(value, mode, algorithm) {
  return Number.isInteger(value) && value >= demoMinLength(mode, algorithm) && value <= MAX_DEMO_LENGTH &&
    (mode !== 'noise' || onGrid(value, MIN_DEMO_LENGTH, MAX_DEMO_LENGTH, NOISE.filter_length_increment));
}
export function validNoiseIntensity(value) {
  return Number.isInteger(value) && onGrid(value, NOISE.min_noise_intensity, NOISE.max_noise_intensity, NOISE.noise_intensity_increment);
}
export function validateDemoLengths(values, mode, algorithm) {
  if (!values.length || values.some(value => !validDemoLength(value, mode, algorithm))) {
    throw Error('Use filter lengths from ' + demoMinLength(mode, algorithm) + ' to ' + MAX_DEMO_LENGTH + ' taps' + (mode === 'noise' ? ' in increments of ' + NOISE.filter_length_increment : '') + '.');
  }
}
export const PARAMETER_NAMES = Object.keys(SIM_DEFAULTS);
export const parameterLabel = name => name.endsWith('RLS') ? 'Forgetting Factor' : 'Step Size';
// Noise Reduction sliders use fixed, practical ranges. The underlying
// algorithms and Simulation retain their wider mathematical bounds.
export function noiseParameterRange(name) {
  const range = name.endsWith('RLS')
    ? {min: name === 'FxRLS' ? NOISE.fxrls_min_forgetting_factor : NOISE.min_forgetting_factor, max: NOISE.max_forgetting_factor, step: GENERAL.forgetting_factor_increment}
    : {min: NOISE.min_step_size, max: name === 'FxLMS' ? NOISE.fxlms_max_step_size : NOISE.max_step_size, step: GENERAL.step_size_increment};
  // Derive display precision from the configured grid, not fixed decimals.
  const digits = Math.max(...Object.values(range).map(v => {
    const [mantissa, exponent = '0'] = String(v).split('e');
    return Math.max(0, (mantissa.split('.')[1]?.length ?? 0) - Number(exponent));
  }));
  return {...range, digits};
}
export function validNoiseParameter(name, value) {
  const {min, max, step} = noiseParameterRange(name);
  return validParameter(name, value) && onGrid(value, min, max, step);
}
export function noiseParameterValue(name, value) {
  return validNoiseParameter(name, value) ? value : NOISE_DEFAULTS[name];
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
if (!Number.isInteger(GENERAL.sample_rate) || GENERAL.sample_rate <= 0 ||
    !Number.isFinite(GENERAL.secondary_path_scale) || GENERAL.secondary_path_scale === 0)
  throw Error('Use a positive integer sample rate and a finite nonzero secondary path scale.');
for (const value of [GENERAL.secondary_path_step_size, GENERAL.max_filter_output,
  ...[SIMULATION, OPTIMIZATION, NOISE].flatMap(mode =>
    ['nlms', 'fxnlms', 'rls', 'fxrls'].map(name => mode[name + '_regularization']))])
  if (!Number.isFinite(value) || value <= 0) throw Error('Filter settings must be positive.');
if (!METHODS.includes(OPTIMIZATION.algorithm) || !METHODS.includes(NOISE.selected_algorithm) ||
    !['clean', 'noise', 'noisy', 'filtered'].includes(NOISE.web_playback_signal))
  throw Error('Invalid configured algorithm or playback signal.');
for (const count of [SIMULATION.mse_tail_samples, NOISE.moving_average_samples])
  if (!Number.isInteger(count) || count < 1) throw Error('Averaging windows must be positive integers.');
for (const [mode, defaults, values] of [
  ['simulation', SIM_DEFAULTS, SIM_LENGTHS],
  ['noise', NOISE_DEFAULTS, NOISE_LENGTHS]
]) {
  for (const name of METHODS) validateDemoLengths([values[name]], mode, name);
  filterParameters(defaults);
}
if (!validNoiseIntensity(NOISE.noise_intensity) ||
    Object.entries(NOISE_DEFAULTS).some(([name, value]) => !validNoiseParameter(name, value)))
  throw Error('Configured noise intensity and adaptation values must match their slider limits and increments.');
for (const name of METHODS) {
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
