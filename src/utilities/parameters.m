function p = parameters(p)
% Default execution parameters and input validation
%
% Input:
%   p : [struct] optional execution parameters to validate
%
% Output:
%   p : [struct] default or validated execution parameters

defaults = struct('d', 4, 'p', 0, 'T', 2000, 'N', 200, 'L', 10, ...
    'L_vec', [10, 12, 14, 16], 'mu_vec', [0.01, 0.03, 0.05, 0.07, 0.1], ...
    'alg', 'LMS', 'play', 'none');
beta_default = [0.99, 0.995, 0.997, 0.998, 0.999];
if nargin == 0
    p = defaults;
    p.beta_vec = beta_default;
    p.simulation = filterparameters('simulation');
    p.noise = filterparameters('noise');
    return
end
assert(isstruct(p) && isscalar(p) && all(isfield(p, fieldnames(defaults))), ...
    'Execution parameters must contain all required fields.');

if ~isfield(p, 'beta_vec')
    p.beta_vec = beta_default;
end
validateattributes(p.beta_vec, {'numeric'}, {'vector', 'real', 'finite', 'positive', '<', 1, 'nonempty'}, '', 'Forgetting Factors');
assert(numel(unique(p.beta_vec)) == numel(p.beta_vec), 'Forgetting Factors must not contain duplicates.');
validateattributes(p.d, {'numeric'}, {'scalar', 'real', 'finite', 'positive'}, '', 'Recording Duration');
validateattributes(p.p, {'numeric'}, {'scalar', 'real', 'integer', '>=', 0, '<=', 1}, '', 'Play Recording');
validateattributes(p.T, {'numeric'}, {'scalar', 'real', 'finite', 'integer', 'positive'}, '', 'Iterations');
validateattributes(p.N, {'numeric'}, {'scalar', 'real', 'finite', 'integer', 'positive'}, '', 'Experiments');
validateattributes(p.L, {'numeric'}, {'scalar', 'real', 'finite', 'integer', 'positive', '<=', p.T}, '', 'Filter Length');
validateattributes(p.L_vec, {'numeric'}, {'vector', 'real', 'finite', 'integer', 'positive', 'nonempty', '<=', p.T}, '', 'Filter Lengths');
validateattributes(p.mu_vec, {'numeric'}, {'vector', 'real', 'finite', 'positive', 'nonempty'}, '', 'Step Sizes');
assert(numel(unique(p.L_vec)) == numel(p.L_vec), 'Filter Lengths must not contain duplicates.');
assert(numel(unique(p.mu_vec)) == numel(p.mu_vec), 'Step Sizes must not contain duplicates.');
assert(ischar(p.alg) && isrow(p.alg) && any(strcmpi(p.alg, ...
    {'W', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'})), 'Invalid optimization algorithm.');
assert(ischar(p.play) && isrow(p.play) && any(strcmpi(p.play, ...
    {'none', 's', 'fx', 'd', 'dfx', 'w', 'lms', 'nlms', 'rls', 'fxlms', 'fxnlms', 'fxrls'})), 'Invalid playback signal.');

if any(strcmpi(p.alg, {'NLMS', 'FxNLMS'}))
    assert(all(p.mu_vec < 2), 'Normalized LMS step sizes must be less than 2.');
end

for mode = {'simulation', 'noise'}
    name = mode{1};
    if isfield(p, name)
        p.(name) = filterparameters(name, p.(name));
    else
        p.(name) = filterparameters(name);
    end
end

p.L_vec = p.L_vec(:)';
p.mu_vec = p.mu_vec(:)';
p.beta_vec = p.beta_vec(:)';
end
