// MATLAB defaults are mirrored in src/utilities/filterparameters.m.
// Tuned across both bundled speech samples, several noise levels and lengths.
export const NOISE_DEFAULTS = Object.freeze({LMS: .05, NLMS: .05, RLS: .999, FxLMS: .35, FxNLMS: .12, FxRLS: .998});
export const SIM_DEFAULTS = Object.freeze({LMS: .05, NLMS: .5, RLS: .997, FxLMS: .1, FxNLMS: .3, FxRLS: .997});
// Conservative interface limits; analytical routines can still test
// wider ranges explicitly, including unstable cases.
export const MIN_DEMO_LENGTH = 4;
export const MAX_DEMO_LENGTH = 16;
export const MAX_EXPERIMENTS = 1000;
// Short models can also yield a poor secondary-path estimate in the
// white-noise simulation; use the validated 10–16 range for filtered analysis.
export const demoMinLength = (mode, algorithm = '') =>
  mode === 'simulation' || (mode === 'optimization' && algorithm.startsWith('Fx')) ? 10 : MIN_DEMO_LENGTH;
export function validDemoLength(value, mode, algorithm) {
  return Number.isInteger(value) && value >= demoMinLength(mode, algorithm) && value <= MAX_DEMO_LENGTH;
}
export function validateDemoLengths(values, mode, algorithm) {
  if (!values.length || values.some(value => !validDemoLength(value, mode, algorithm))) {
    throw Error('Use filter lengths from ' + demoMinLength(mode, algorithm) + ' to 16 taps.');
  }
}
export const PARAMETER_NAMES = Object.keys(SIM_DEFAULTS);
export const parameterLabel = name => name.endsWith('RLS') ? 'Forgetting Factor' : 'Step Size';
// Noise Reduction sliders use fixed, practical ranges. The underlying
// algorithms and Simulation retain their wider mathematical bounds.
export function noiseParameterRange(name) {
  return name.endsWith('RLS')
    ? {min: name === 'FxRLS' ? .997 : .99, max: .999, step: .001, digits: 3}
    : {min: .01, max: name === 'FxLMS' ? .4 : .15, step: .01, digits: 2};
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
