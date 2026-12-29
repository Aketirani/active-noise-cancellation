function [yhat, se] = rls(x, y, L, beta, lambda, checkpoint)
% Performs the Recursive Least Squares (RLS) algorithm
%
% Inputs:
%   x          : [Nx1] reference signal x(n)
%   y          : [Nx1] desired signal d(n)
%   L          : [1x1] filter length (positive integer)
%   beta       : [1x1] forgetting factor (0 < beta < 1)
%   lambda     : [1x1] regularization (positive scalar)
%   checkpoint : [function handle] optional cancellation callback
%
% Outputs:
%   yhat : [Nx1] filter output y(n)
%   se   : [Nx1] squared error e(n)^2

% validate inputs
assert(isvector(x) && isvector(y) && numel(x) == numel(y) && ...
    isscalar(L) && L >= 1 && L == fix(L) && L <= numel(y), ...
    'Signals must be equal-length vectors with at least L samples.');
x = double(x(:)); y = double(y(:));
validateattributes(beta, {'numeric'}, {'scalar', 'real', 'finite', '>', 0, '<', 1});
validateattributes(lambda, {'numeric'}, {'scalar', 'real', 'finite', 'positive'});

% initialize variables
yhat = zeros(size(y)); % filter output y(n)
e = zeros(size(y));    % estimation error e(n)
w = zeros(L,1);        % adaptive filter weights
xn = zeros(L,1);       % reference signal delay line
Pn = 1/lambda*eye(L);  % initial inverse correlation matrix

% perform algorithm
for n = 1:length(y)
    if nargin >= 6 && mod(n, 1024) == 0
        checkpoint();
    end
    xn = [x(n); xn(1:L-1)];     % update reference signal vector
    yhat(n) = w'*xn;            % calculate filter output
    e(n) = y(n)-yhat(n);        % calculate estimation error
    zn = Pn*xn;                 % inverse correlation times reference vector
    Kn = zn/(beta+xn'*zn);      % calculate RLS gain
    w = w+Kn*e(n);              % update RLS weights
    Pn = (Pn-Kn*(xn'*Pn))/beta; % update inverse correlation matrix
end

% calculate squared error
if nargout > 1
    se = e.^2; % calculate squared error
end
