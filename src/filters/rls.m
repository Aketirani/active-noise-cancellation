function [yhat, se] = rls(x, y, L, beta, lambda)
% Performs the Recursive Least Squares (RLS) algorithm
%
% Inputs:
%   x      : [Nx1] input signal
%   y      : [Nx1] desired signal
%   L      : [1x1] filter length (positive integer)
%   beta   : [1x1] forgetting factor (0 < beta < 1)
%   lambda : [1x1] regularization (positive scalar)
%
% Outputs:
%   yhat : [Nx1] filter output
%   se   : [Nx1] squared error

% validate inputs
assert(isnumeric(x) && isnumeric(y) && isvector(x) && isvector(y) && numel(x) == numel(y), ...
    'Input and desired signals must be numeric vectors of the same length')
validateattributes(L, {'numeric'}, {'scalar', 'integer', 'positive', 'finite'});
validateattributes(beta, {'numeric'}, {'scalar', 'real', 'finite', '>', 0, '<', 1});
validateattributes(lambda, {'numeric'}, {'scalar', 'real', 'finite', 'positive'});

% initialize variables
yhat = zeros(size(y));
e = zeros(size(y));
w = zeros(L,1);
xn = zeros(L,1);
Pn = 1/lambda*eye(L);

% perform algorithm
for n = 1:length(y)
    xn = [x(n); xn(1:L-1)];      % shift input signal
    yhat(n) = w'*xn;             % get filter output
    e(n) = y(n)-yhat(n);         % calculate error
    zn = Pn*xn;                  % calculate intermediate vector
    Kn = zn/(beta+xn'*zn);       % Kalman gain, this term may be unstable
    w = w+Kn*e(n);               % update weights
    Pn = beta^-1*(Pn-Kn*xn'*Pn); % update inverse correlation matrix
end

% calculate squared error
se = e.^2;
