function p = parameters(p, interfaceLimits)
% Default execution parameters and independent mode validation.
% Legacy flat parameter structs are accepted and migrated to mode settings.

methods = {'W', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'};
lengths = struct();
for name = methods
    lengths.(name{1}) = 10;
end
defaults.simulation = struct('T', 2000, 'N', 200, ...
    'lengths', lengths, ...
    'filters', filterparameters('simulation'));
defaults.optimization = struct('alg', 'LMS', 'T', 2000, 'N', 200, ...
    'L_vec', [10, 12, 14, 16], 'mu_vec', [0.01, 0.03, 0.05, 0.07, 0.1], ...
    'beta_vec', [0.99, 0.995, 0.997, 0.998, 0.999]);
defaults.noise = struct('sample', 'speech', 'intensity', 100, 'L', 10, ...
    'filters', filterparameters('noise'), 'play', 'none');
defaults.recording = struct('d', 4, 'p', 0);
if nargin == 0
    p = defaults;
    return
end
if nargin < 2, interfaceLimits = false; end
assert(isstruct(p) && isscalar(p), 'Execution parameters must be a scalar struct.');
legacy = {'d', 'p', 'T', 'N', 'L', 'L_vec', 'mu_vec', 'alg', 'play'};
if all(isfield(p, legacy))
    old = p;
    p = defaults;
    p.simulation.T = old.T;
    p.simulation.N = old.N;
    for name = methods
        p.simulation.lengths.(name{1}) = old.L;
    end
    p.optimization.T = old.T;
    p.optimization.N = old.N;
    for name = {'alg', 'L_vec', 'mu_vec', 'beta_vec'}
        if isfield(old, name{1})
            p.optimization.(name{1}) = old.(name{1});
        end
    end
    p.noise.L = old.L;
    p.noise.play = old.play;
    p.recording = struct('d', old.d, 'p', old.p);
    for name = {'simulation', 'noise'}
        if isfield(old, name{1})
            p.(name{1}).filters = old.(name{1});
        end
    end
end
for name = fieldnames(defaults)'
    key = name{1};
    assert(isfield(p, key) && isstruct(p.(key)) && isscalar(p.(key)) && ...
        all(isfield(p.(key), fieldnames(defaults.(key)))), ...
        'Missing or invalid %s parameters.', key);
end
s = p.simulation;
o = p.optimization;
n = p.noise;
r = p.recording;
for mode = {'simulation', 'optimization'}
    v = p.(mode{1});
    validateattributes(v.T, {'numeric'}, {'scalar', 'real', 'finite', 'integer', 'positive'}, '', [mode{1} ' iterations']);
    validateattributes(v.N, {'numeric'}, {'scalar', 'real', 'finite', 'integer', 'positive'}, '', [mode{1} ' experiments']);
end
assert(isstruct(s.lengths) && isscalar(s.lengths) && ...
    isequal(sort(fieldnames(s.lengths)), sort(methods(:))), 'Provide a filter length for each simulation algorithm.');
for name = methods
    validateattributes(s.lengths.(name{1}), {'numeric'}, {'scalar', 'real', 'finite', 'integer', 'positive', '<=', s.T}, '', [name{1} ' filter length']);
end
p.simulation.filters = filterparameters('simulation', s.filters);
validateattributes(o.L_vec, {'numeric'}, {'vector', 'real', 'finite', 'integer', 'positive', 'nonempty', '<=', o.T}, '', 'Optimization filter lengths');
assert(ischar(o.alg) && isrow(o.alg) && any(strcmpi(o.alg, methods)), 'Invalid optimization algorithm.');
active = {'L_vec'};
if endsWith(lower(o.alg), 'lms')
    validateattributes(o.mu_vec, {'numeric'}, {'vector', 'real', 'finite', 'positive', 'nonempty'}, '', 'Step sizes');
    if any(strcmpi(o.alg, {'NLMS', 'FxNLMS'}))
        assert(all(o.mu_vec < 2), 'Normalized LMS step sizes must be less than 2.');
    end
    active{end+1} = 'mu_vec';
elseif endsWith(lower(o.alg), 'rls')
    validateattributes(o.beta_vec, {'numeric'}, {'vector', 'real', 'finite', 'positive', '<', 1, 'nonempty'}, '', 'Forgetting factors');
    active{end+1} = 'beta_vec';
end
for name = active
    v = o.(name{1});
    assert(numel(unique(v)) == numel(v), 'Optimization candidates must not contain duplicates.');
    p.optimization.(name{1}) = v(:)';
end
assert(ischar(n.sample) && any(strcmp(n.sample, {'speech', 'rec'})), 'Invalid speech sample.');
validateattributes(n.intensity, {'numeric'}, {'scalar', 'real', 'finite', '>=', 25, '<=', 150}, '', 'Noise intensity (%)');
validateattributes(n.L, {'numeric'}, {'scalar', 'real', 'finite', 'integer', 'positive'}, '', 'Noise reduction filter length');
p.noise.filters = filterparameters('noise', n.filters);
assert(ischar(n.play) && isrow(n.play) && any(strcmpi(n.play, ...
    {'none', 's', 'fx', 'd', 'dfx', 'w', 'lms', 'nlms', 'rls', 'fxlms', 'fxnlms', 'fxrls'})), 'Invalid playback signal.');
validateattributes(r.d, {'numeric'}, {'scalar', 'real', 'finite', 'positive'}, '', 'Recording duration');
validateattributes(r.p, {'numeric'}, {'scalar', 'real', 'integer', '>=', 0, '<=', 1}, '', 'Play recording');

% Match browser control limits while retaining wider analytical inputs.
if interfaceLimits
    for mode = {'simulation', 'optimization'}
        v = p.(mode{1});
        assert(v.T >= 100 && v.T <= 10000, 'Iterations must be 100–10000.');
        assert(v.N <= 1000, 'Experiments must be 1–1000.');
    end
    for name = methods
        L = s.lengths.(name{1});
        assert(L >= 10 && L <= 16, 'Simulation filter lengths must be 10–16 taps.');
    end
    minimum = 4;
    if startsWith(lower(o.alg), 'fx'), minimum = 10; end
    assert(all(o.L_vec >= minimum & o.L_vec <= 16) && numel(o.L_vec) <= 8, ...
        'Use 1–8 distinct filter lengths between %d and 16 taps.', minimum);
    for name = active(2:end)
        assert(numel(o.(name{1})) <= 12, 'Use at most 12 parameter candidates.');
    end
    assert(n.L >= 4 && n.L <= 16 && mod(n.L,2) == 0, 'Noise filter length must be 4–16 taps in steps of 2.');
    assert(mod(n.intensity,5) == 0, 'Noise intensity must increase in steps of 5%%.');
    for name = fieldnames(p.noise.filters)'
        key = name{1};
        value = p.noise.filters.(key);
        if endsWith(key, 'RLS')
            lo = 0.99; hi = 0.999; scale = 1000;
            if strcmp(key, 'FxRLS'), lo = 0.997; end
        else
            lo = 0.01; hi = 0.15; scale = 100;
            if strcmp(key, 'FxLMS'), hi = 0.4; end
        end
        assert(value >= lo && value <= hi && abs(value*scale-round(value*scale)) < 1e-8, ...
            '%s must be between %g and %g in steps of %g.', key, lo, hi, 1/scale);
    end
end
end
