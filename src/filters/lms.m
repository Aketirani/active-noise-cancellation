function [yhat, se, w, xn] = lms(x, y, L, mu, checkpoint)
% Performs the Least Mean Squares (LMS) algorithm
%
% Inputs:
%   x          : [Nx1] input signal
%   y          : [Nx1] desired signal
%   L          : [1x1] filter length (positive integer)
%   mu         : [1x1] step size (positive scalar)
%   checkpoint : [function handle] optional cancellation callback
%
% Outputs:
%   yhat : [Nx1] filter output
%   se   : [Nx1] squared error
%   w    : [Lx1] adaptive filter weights
%   xn   : [Lx1] delayed input signal

% validate inputs
[x, y] = validatesignals(x, y, L);
validateattributes(mu, {'numeric'}, {'scalar', 'real', 'finite', 'positive'});

% initialize variables
yhat = zeros(size(y));
e = zeros(size(y));
w = zeros(L,1);
xn = zeros(L,1);

% perform algorithm
for n = 1:length(y)
    if nargin >= 5 && mod(n, 1024) == 0
        checkpoint();
    end
    xn = [x(n); xn(1:L-1)]; % shift input signal
    yhat(n) = w'*xn;        % get filter output
    e(n) = y(n)-yhat(n);    % calculate error
    w = w+mu*e(n)*xn;       % update weights
end

% calculate squared error
if nargout > 1
    se = e.^2;
end
