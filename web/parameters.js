// MATLAB defaults are mirrored in src/utilities/filterparameters.m.
export const NOISE_DEFAULTS = Object.freeze({LMS: .05, NLMS: .05, RLS: .997, FxLMS: .3, FxNLMS: .1, FxRLS: .997});
export const SIM_DEFAULTS = Object.freeze({LMS: .05, NLMS: .5, RLS: .997, FxLMS: .1, FxNLMS: .3, FxRLS: .997});
export const PARAMETER_NAMES = Object.keys(SIM_DEFAULTS);
export const parameterLabel = name => name.endsWith('RLS') ? 'Forgetting Factor' : 'Step Size';
// Noise Reduction sliders use fixed, practical ranges. The underlying
// algorithms and Simulation retain their wider mathematical bounds.
export function noiseParameterRange(name) {
  return name.endsWith('RLS')
    ? {min: .99, max: .999, step: .001, digits: 3}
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
