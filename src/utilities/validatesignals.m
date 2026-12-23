function [x, y] = validatesignals(x, y, L)
% Validate filter inputs and return column vectors
validateattributes(x, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
validateattributes(y, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
assert(numel(x) == numel(y), 'Input and desired signals must have the same length.')
validateattributes(L, {'numeric'}, {'scalar', 'integer', 'positive', 'finite', '<=', numel(y)});
x = double(x(:));
y = double(y(:));
