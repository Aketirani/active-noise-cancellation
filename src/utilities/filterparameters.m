function p = filterparameters(mode, p)
% Default and validated adaptive filter settings by execution mode.
switch mode
    case 'simulation'
        defaults = struct('LMS', 0.05, 'NLMS', 0.5, 'RLS', 0.997, ...
            'FxLMS', 0.1, 'FxNLMS', 0.3, 'FxRLS', 0.997);
    case 'noise'
        % Tuned across both bundled speech samples and multiple noise levels.
        defaults = struct('LMS', 0.05, 'NLMS', 0.05, 'RLS', 0.999, ...
            'FxLMS', 0.35, 'FxNLMS', 0.12, 'FxRLS', 0.998);
    otherwise
        error('Invalid filter parameter mode.');
end
if nargin < 2
    p = defaults;
    return
end
assert(isstruct(p) && isscalar(p) && all(isfield(defaults, fieldnames(p))), ...
    'Invalid adaptive filter parameter fields.');
names = fieldnames(defaults);
for i = 1:numel(names)
    name = names{i};
    if ~isfield(p, name)
        p.(name) = defaults.(name);
    end
    attributes = {'scalar', 'real', 'finite', 'positive'};
    label = [name, ' Step Size'];
    if endsWith(name, 'RLS')
        attributes = [attributes, {'<', 1}];
        label = [name, ' Forgetting Factor'];
    elseif endsWith(name, 'NLMS')
        attributes = [attributes, {'<', 2}];
    end
    validateattributes(p.(name), {'numeric'}, attributes, '', label);
end
end
