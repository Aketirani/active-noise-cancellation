function [yhat, se] = wiener(x, y, L)
% Performs the Wiener algorithm
%
% Inputs:
%   x : [Nx1] input signal
%   y : [Nx1] desired signal
%   L : [1x1] filter length (positive integer)
%
% Outputs:
%   yhat : [Nx1] filter output
%   se   : [Nx1] squared error

% validate inputs
assert(isnumeric(x) && isnumeric(y) && isvector(x) && isvector(y) && numel(x) == numel(y), ...
    'Input and desired signals must be numeric vectors of the same length')
validateattributes(L, {'numeric'}, {'scalar', 'integer', 'positive', 'finite', '<=', numel(y)});
x = x(:);
y = y(:);

% perform algorithm
rxx = xcorr(x,L-1,'biased');   % autocorrelation of reference signal
R = toeplitz(rxx(L:end));      % Toeplitz matrix
rdx = xcorr(y,x,L-1,'biased'); % cross-correlation
w = R\rdx(L:end);              % estimated weights
yhat = filter(w,1,x);          % filter reference signal
e = y-yhat;                    % calculate error

% calculate squared error
se = e.^2;
