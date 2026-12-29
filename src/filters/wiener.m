function [yhat, se] = wiener(x, y, L)
% Performs the Wiener algorithm
%
% Inputs:
%   x : [Nx1] reference signal x(n)
%   y : [Nx1] desired signal d(n)
%   L : [1x1] filter length (positive integer)
%
% Outputs:
%   yhat : [Nx1] filter output y(n)
%   se   : [Nx1] squared error e(n)^2

% validate inputs
assert(isvector(x) && isvector(y) && numel(x) == numel(y) && ...
    isscalar(L) && L >= 1 && L == fix(L) && L <= numel(y), ...
    'Signals must be equal-length vectors with at least L samples.');
x = double(x(:)); y = double(y(:));

% perform algorithm
rxx = xcorr(x,L-1,'biased');   % reference autocorrelation
R = toeplitz(rxx(L:end));      % reference autocorrelation matrix
rdx = xcorr(y,x,L-1,'biased'); % desired-reference cross-correlation
if rcond(R) < eps
    w = pinv(R)*rdx(L:end);    % solve using pseudoinverse
else
    w = R\rdx(L:end);          % solve Wiener normal equation
end
yhat = filter(w,1,x);          % calculate filter output
e = y-yhat;                    % calculate estimation error

% calculate squared error
if nargout > 1
    se = e.^2; % calculate squared error
end
