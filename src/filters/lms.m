function [yhat, se, w, xn] = lms(x, y, L, mu)
% Performs the Least Mean Squares (LMS) algorithm
%
% Inputs:
%   x    : [Nx1] input signal
%	y    : [Nx1] desired signal
%	L    : [1x1] filter length (positive integer)
%	mu   : [1x1] step size (positive scalar)
%
% Outputs:
%	yhat : [Nx1] filter output
%	se   : [Nx1] squared error
%   w    : [Lx1] weighting coefficients for the filtered reference signal
%   xn   : [Lx1] delayed input signal

% validate inputs
validateattributes(x, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
validateattributes(y, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
assert(numel(x) == numel(y), 'Input and desired signals must have the same length')
validateattributes(L, {'numeric'}, {'scalar', 'integer', 'positive', 'finite'});
x = x(:);
y = y(:);
assert(mu>0, 'Step size must be a positive scalar')

% initialize variables
yhat = zeros(size(y));
e = zeros(size(y));
w = zeros(L,1);
xn = zeros(L,1);

% perform algorithm
for n = 1:length(y)
    xn = [x(n); xn(1:L-1)]; % get xn
    yhat(n) = w'*xn;        % get filter output
    e(n) = y(n)-yhat(n);    % calculate error
    w = w+mu*e(n)*xn;       % update iteration
end

% calculate squared error
se = e.^2; 
