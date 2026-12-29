function p = parameters(p, interfaceLimits)
% Default execution parameters and independent mode validation.
% Legacy flat parameter structs are accepted and migrated to mode settings.

methods = {'W', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'};
defaults = defaultparameters();
if nargin == 0
    p = parameters(defaults, true);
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
% Migrate older mode structs and explicit scalar noise length overrides.
if ~isfield(p, 'general'), p.general = defaults.general; end
if ~isfield(p.optimization, 'grids'), p.optimization.grids = defaults.optimization.grids; end
if isfield(p.noise, 'L')
    for name = methods, p.noise.lengths.(name{1}) = p.noise.L; end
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
g = defaults.general;
cfg = loadparameterconfig();
nc = cfg.noise_reduction;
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
validateattributes(n.intensity, {'numeric'}, {'scalar', 'real', 'finite', '>=', nc.min_noise_intensity, '<=', nc.max_noise_intensity}, '', 'Noise intensity (%)');
assert(isstruct(n.lengths) && isequal(sort(fieldnames(n.lengths)), sort(methods(:))), 'Provide a noise filter length for each algorithm.');
for name = methods
    validateattributes(n.lengths.(name{1}), {'numeric'}, {'scalar', 'real', 'finite', 'integer', 'positive'}, '', 'Noise reduction filter length');
end
p.noise.filters = filterparameters('noise', n.filters);
assert(ischar(n.play) && isrow(n.play) && any(strcmpi(n.play, ...
    {'none', 's', 'fx', 'd', 'dfx', 'w', 'lms', 'nlms', 'rls', 'fxlms', 'fxnlms', 'fxrls'})), 'Invalid playback signal.');
validateattributes(r.d, {'numeric'}, {'scalar', 'real', 'finite', 'positive'}, '', 'Recording duration');
validateattributes(r.p, {'numeric'}, {'scalar', 'real', 'integer', '>=', 0, '<=', 1}, '', 'Play recording');

% Match browser control limits while retaining wider analytical inputs.
if interfaceLimits
    for mode = {'simulation', 'optimization'}
        v = p.(mode{1});
        assert(v.T >= g.min_iterations && v.T <= g.max_iterations, ...
            'Iterations must be %d–%d.', g.min_iterations, g.max_iterations);
        assert(v.N <= g.max_experiments, 'Experiments must be 1–%d.', g.max_experiments);
    end
    for name = methods
        L = s.lengths.(name{1});
        assert(L >= g.filtered_analysis_min_length && L <= g.max_filter_length, ...
            'Simulation filter lengths must be %d–%d taps.', g.filtered_analysis_min_length, g.max_filter_length);
        key = name{1};
        grid = o.grids.(key);
        if strcmpi(key, o.alg)
            grid.L_vec = o.L_vec;
            if endsWith(key,'LMS'), grid.mu_vec = o.mu_vec; end
            if endsWith(key,'RLS'), grid.beta_vec = o.beta_vec; end
        end
        minimum = g.min_filter_length;
        if startsWith(key,'Fx'), minimum = g.filtered_analysis_min_length; end
        validateattributes(grid.L_vec, {'numeric'}, {'vector','finite','integer','nonempty','>=',minimum,'<=',min(g.max_filter_length,o.T)});
        assert(numel(grid.L_vec) <= g.max_length_candidates && numel(unique(grid.L_vec)) == numel(grid.L_vec), 'Invalid or duplicate optimization lengths for %s.', key);
        if endsWith(key,'LMS')
            v = grid.mu_vec;
            validateattributes(v, {'numeric'},{'vector','finite','positive','nonempty'});
            if endsWith(key,'NLMS'), assert(all(v < 2), 'Normalized LMS step sizes must be less than 2.'); end
        elseif endsWith(key,'RLS')
            v = grid.beta_vec;
            validateattributes(v, {'numeric'},{'vector','finite','positive','<',1,'nonempty'});
        else
            v = [];
        end
        assert(numel(v) <= g.max_parameter_candidates && numel(unique(v)) == numel(v), 'Invalid or duplicate optimization parameters for %s.', key);
        p.optimization.grids.(key) = grid;
        L = n.lengths.(key);
        assert(L >= g.min_filter_length && L <= g.max_filter_length && mod(L-g.min_filter_length,nc.filter_length_increment) == 0, ...
            'Noise filter length must be %d–%d taps in steps of %d.', g.min_filter_length,g.max_filter_length,nc.filter_length_increment);
    end
    assert(mod(n.intensity-nc.min_noise_intensity,nc.noise_intensity_increment) == 0, 'Invalid noise intensity increment.');
    for name = fieldnames(p.noise.filters)'
        key = name{1};
        value = p.noise.filters.(key);
        if endsWith(key, 'RLS')
            lo = nc.min_forgetting_factor; hi = nc.max_forgetting_factor; increment = g.forgetting_factor_increment;
            if strcmp(key, 'FxRLS'), lo = nc.FxRLS_min_forgetting_factor; end
        else
            lo = nc.min_step_size; hi = nc.max_step_size; increment = g.step_size_increment;
            if strcmp(key, 'FxLMS'), hi = nc.FxLMS_max_step_size; end
        end
        ticks = (value-lo)/increment;
        assert(value >= lo && value <= hi && abs(ticks-round(ticks)) < 1e-8, ...
            '%s must be between %g and %g in steps of %g.', key, lo, hi, increment);
    end
end
end
