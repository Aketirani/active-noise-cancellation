function [yhat, se] = fxrls(x, y, L, beta, lambda, Sw, Shw, Shx, checkpoint)
% Performs the Filtered Recursive Least Squares (FxRLS) algorithm
%
% Inputs:
%   x          : [Nx1] input signal
%   y          : [Nx1] desired signal
%   L          : [1x1] filter length (positive integer)
%   beta       : [1x1] forgetting factor (0 < beta < 1)
%   lambda     : [1x1] regularization (positive scalar)
%   Sw         : [Px1] secondary path coefficients (optional, default=zeros(L,1))
%   Shw        : [Lx1] estimated secondary path coefficients (optional, default=zeros(L,1))
%   Shx        : [Lx1] initial reference signal state (optional, default=zeros(L,1))
%   checkpoint : [function handle] optional cancellation callback
%
% Outputs:
%   yhat : [Nx1] filter output
%   se   : [Nx1] squared error

% validate inputs
[x, y] = validatesignals(x, y, L);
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

[Sw, Shw, Shx] = validatepath(Sw, Shw, Shx, L);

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
    if nargin >= 9 && mod(n, 1024) == 0
        checkpoint();
    end
    Wx = [x(n); Wx(1:L-1)];                 % shift input signal
    Wy = Ww'*Wx;                            % controller output
    Sx = [Wy; Sx(1:length(Sx)-1)];          % shift controller output
    Sy(n) = Sw'*Sx;                         % secondary path output
    Shx = [x(n); Shx(1:L-1)];               % shift input signal for filtered reference signal
    Shy = [Shw'*Shx; Shy(1:L-1)];           % update filtered reference
    e(n) = y(n)-Sy(n);                      % calculate error
    zn = Pn*Shy;                            % calculate intermediate vector
    Kn = zn/(beta+Shy'*zn);                 % Kalman gain
    Pn = beta^-1*Pn-(beta^-1*Kn)*(Shy'*Pn); % update inverse correlation matrix
    Ww = Ww+Kn*e(n);                        % update weights
end

% calculate output variables
yhat = Sy; % filter output
if nargout > 1
    se = e.^2; % squared error
end
