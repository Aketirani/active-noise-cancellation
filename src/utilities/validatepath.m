function [Sw, Shw, Shx] = validatepath(Sw, Shw, Shx, L)
% Validate secondary path coefficients and initial state
validateattributes(Sw, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
validateattributes(Shw, {'numeric'}, {'vector', 'real', 'finite', 'numel', L});
validateattributes(Shx, {'numeric'}, {'vector', 'real', 'finite', 'numel', L});
Sw = double(Sw(:));
Shw = double(Shw(:));
Shx = double(Shx(:));
