function [yhat, se] = fxlms(x, y, L, mu, Sw, Shw, Shx, checkpoint)
% Performs the Filtered-X Least Mean Squares (FxLMS) algorithm
%
% Inputs:
%   x          : [Nx1] reference signal x(n)
%   y          : [Nx1] desired signal d(n)
%   L          : [1x1] filter length (positive integer)
%   mu         : [1x1] step size (positive scalar)
%   Sw         : [Px1] secondary path coefficients (optional, default=zeros(L,1))
%   Shw        : [Lx1] estimated secondary path coefficients (optional, default=zeros(L,1))
%   Shx        : [Lx1] estimated secondary path input state (optional, default=zeros(L,1))
%   checkpoint : [function handle] optional cancellation callback
%
% Outputs:
%   yhat : [Nx1] secondary path output y'(n)
%   se   : [Nx1] squared error e(n)^2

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
Sy = zeros(size(y));  % secondary path output y'(n)
e = zeros(size(y));   % estimation error e(n)
Wx = zeros(L,1);      % controller input delay line
Ww = zeros(L,1);      % controller weights
Sx = zeros(size(Sw)); % secondary path input delay line
Shy = zeros(L,1);     % filtered reference delay line

% perform algorithm
for n = 1:length(y)
    if nargin >= 8 && mod(n, 1024) == 0
        checkpoint();
    end
    Wx = [x(n); Wx(1:L-1)];        % update controller input vector
    Wy = Ww'*Wx;                   % calculate controller output y(n)
    Sx = [Wy; Sx(1:length(Sx)-1)]; % update secondary path input vector
    Sy(n) = Sw'*Sx;                % calculate secondary path output y'(n)
    Shx = [x(n); Shx(1:L-1)];      % update estimated path input vector
    Shy = [Shw'*Shx; Shy(1:L-1)];  % update filtered reference vector
    e(n) = y(n)-Sy(n);             % calculate estimation error
    Ww = Ww+mu*e(n)*Shy;           % update FxLMS controller weights
end

% calculate output variables
yhat = Sy;     % return secondary path output
if nargout > 1
    se = e.^2; % calculate squared error
end
