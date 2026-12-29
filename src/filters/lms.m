function [yhat, se, w, xn] = lms(x, y, L, mu, checkpoint)
% Performs the Least Mean Squares (LMS) algorithm
%
% Inputs:
%   x          : [Nx1] reference signal x(n)
%   y          : [Nx1] desired signal d(n)
%   L          : [1x1] filter length (positive integer)
%   mu         : [1x1] step size (positive scalar)
%   checkpoint : [function handle] optional cancellation callback
%
% Outputs:
%   yhat : [Nx1] filter output y(n)
%   se   : [Nx1] squared error e(n)^2
%   w    : [Lx1] adaptive filter weights
%   xn   : [Lx1] delayed input signal

% validate inputs
assert(isvector(x) && isvector(y) && numel(x) == numel(y) && ...
    isscalar(L) && L >= 1 && L == fix(L) && L <= numel(y), ...
    'Signals must be equal-length vectors with at least L samples.');
x = double(x(:)); y = double(y(:));
validateattributes(mu, {'numeric'}, {'scalar', 'real', 'finite', 'positive'});

% initialize variables
yhat = zeros(size(y)); % filter output y(n)
e = zeros(size(y));    % estimation error e(n)
w = zeros(L,1);        % adaptive filter weights
xn = zeros(L,1);       % reference signal delay line

% perform algorithm
for n = 1:length(y)
    if nargin >= 5 && mod(n, 1024) == 0
        checkpoint();
    end
    xn = [x(n); xn(1:L-1)]; % update reference signal vector
    yhat(n) = w'*xn;        % calculate filter output
    e(n) = y(n)-yhat(n);    % calculate estimation error
    w = w+mu*e(n)*xn;       % update LMS weights
end

% calculate squared error
if nargout > 1
    se = e.^2; % calculate squared error
end
