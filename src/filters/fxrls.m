function [yhat, se] = fxrls(x, y, L, beta, lambda, Sw, Shw, Shx)
% Performs the Filtered Recursive Least Squares (FxRLS) algorithm
%
% Inputs:
%   x      : [Nx1] input signal
%   y      : [Nx1] desired signal
%   L      : [1x1] filter length (positive integer)
%   beta   : [1x1] forgetting factor (0 < beta < 1)
%   lambda : [1x1] regularization (positive scalar)
%   Sw     : [Px1] secondary path coefficients (optional, default=zeros(L,1))
%   Shw    : [Lx1] estimated secondary path coefficients (optional, default=zeros(L,1))
%   Shx    : [Lx1] initial reference signal state (optional, default=zeros(L,1))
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

% set default values for optional inputs
if nargin<6 || isempty(Sw)
    Sw = zeros(L, 1);
end
if nargin<7 || isempty(Shw)
    Shw = zeros(L, 1);
end
if nargin<8 || isempty(Shx)
    Shx = zeros(L, 1);
end

assert(isnumeric(Sw) && isnumeric(Shw) && isnumeric(Shx) && isvector(Sw) && isvector(Shw) && isvector(Shx) && ...
    numel(Shw) == L && numel(Shx) == L, 'Secondary path coefficients must be numeric vectors with compatible lengths')
Sw = Sw(:);
Shw = Shw(:);
Shx = Shx(:);

% initialize variables
Sy = zeros(size(y));
e = zeros(size(y));
Wx = zeros(L,1);
Ww = zeros(L,1);
Sx = zeros(size(Sw));
Shy = zeros(L,1);
Pn = 1/lambda*eye(L);

% perform algorithm
for n = 1:length(y)
    Wx = [x(n); Wx(1:L-1)];             % shift input signal
    Wy = double(Ww'*Wx);                % controller output
    Sx = [Wy; Sx(1:length(Sx)-1)];      % shift controller output
    Sy(n) = Sw'*Sx;                     % secondary path output
    Shx = [x(n); Shx(1:L-1)];           % shift input signal for filtered reference signal
    Shy = [Shw'*Shx; Shy(1:L-1)];       % update filtered reference
    e(n) = y(n)-Sy(n);                  % calculate error
    zn = Pn*Shy;                        % calculate intermediate vector
    Kn = zn/(beta+Shy'*zn);             % Kalman gain
    Pn = beta^-1*Pn-beta^-1*Kn*Shy'*Pn; % update inverse correlation matrix
    Ww = Ww+Kn*e(n);                    % update weights
end

% calculate output variables
yhat = Sy; % filter output
se = e.^2; % squared error
