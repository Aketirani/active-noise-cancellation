function p = filterparameters(mode, p)
% Default and validated adaptive filter settings by execution mode.
allDefaults = defaultparameters();
assert(any(strcmp(mode, {'simulation', 'noise'})), 'Invalid filter parameter mode.');
defaults = allDefaults.(mode).filters;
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
