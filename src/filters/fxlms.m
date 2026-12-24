function [yhat, se] = fxlms(x, y, L, mu, Sw, Shw, Shx, checkpoint)
% Performs the Filtered Least Mean Squares (FxLMS) algorithm
%
% Inputs:
%   x          : [Nx1] input signal
%   y          : [Nx1] desired signal
%   L          : [1x1] filter length (positive integer)
%   mu         : [1x1] step size (positive scalar)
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
validateattributes(mu, {'numeric'}, {'scalar', 'real', 'finite', 'positive'});

% set default values for optional inputs
if nargin<5 || isempty(Sw)
    Sw = zeros(L, 1);
end
if nargin<6 || isempty(Shw)
    Shw = zeros(L, 1);
end
if nargin<7 || isempty(Shx)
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

% perform algorithm
for n = 1:length(y)
    if nargin >= 8 && mod(n, 1024) == 0
        checkpoint();
    end
    Wx = [x(n); Wx(1:L-1)];        % shift input signal
    Wy = Ww'*Wx;                   % controller output
    Sx = [Wy; Sx(1:length(Sx)-1)]; % shift controller output
    Sy(n) = Sw'*Sx;                % secondary path output
    Shx = [x(n); Shx(1:L-1)];      % shift input signal
    Shy = [Shw'*Shx; Shy(1:L-1)];  % update filtered reference
    e(n) = y(n)-Sy(n);             % calculate error
    Ww = Ww+mu*e(n)*Shy;           % update weights
end

% calculate output variables
yhat = Sy; % filter output
if nargout > 1
    se = e.^2; % squared error
end
