function [yhat, se] = wiener(x, y, L)
% Performs the Weiner algorithm
%
% Inputs:
%   x    : [Nx1] input signal
%   y    : [Nx1] desired signal
%	L    : [1x1] filter length (positive integer)
%
% Outputs:
%   yhat : [Nx1] filter output
%   se   : [Nx1] squared error

% validate inputs
validateattributes(x, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
validateattributes(y, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
assert(numel(x) == numel(y), 'Input vectors x and y must be the same length.');
validateattributes(L, {'numeric'}, {'scalar', 'integer', 'positive', 'finite', '<=', numel(y)});
x = x(:);
y = y(:);

% perform algorithm
rxx = xcorr(y,L-1,'biased');   % cross-correlation
R = toeplitz(rxx(L:end));      % toeplitz matrix
rdx = xcorr(x,y,L-1,'biased'); % cross-correlation
w = R\rdx(L:end);              % estimated weights
yhat = filter(w,1,y);          % filters the data
e = y-yhat;                    % calculate error

% calculate squared error
se = e.^2;
