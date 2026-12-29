function [yhat, se] = fxrls(x, y, L, beta, lambda, Sw, Shw, checkpoint)
% Performs the Filtered-X Recursive Least Squares (FxRLS) algorithm
%
% Inputs:
%   x          : [Nx1] reference signal x(n)
%   y          : [Nx1] desired signal d(n)
%   L          : [1x1] filter length (positive integer)
%   beta       : [1x1] forgetting factor (0 < beta < 1)
%   lambda     : [1x1] regularization (positive scalar)
%   Sw         : [Px1] secondary path coefficients
%   Shw        : [Lx1] estimated secondary path coefficients
%   checkpoint : [function handle] optional cancellation callback
%
% Outputs:
%   yhat : [Nx1] secondary path output y'(n)
%   se   : [Nx1] squared error e(n)^2

% validate inputs
assert(isvector(x) && isvector(y) && numel(x) == numel(y) && ...
    isscalar(L) && L >= 1 && L == fix(L) && L <= numel(y), ...
    'Signals must be equal-length vectors with at least L samples.');
x = double(x(:)); y = double(y(:));
validateattributes(beta, {'numeric'}, {'scalar', 'real', 'finite', '>', 0, '<', 1});
validateattributes(lambda, {'numeric'}, {'scalar', 'real', 'finite', 'positive'});

% The secondary path and its estimate must be explicit.
Sw = double(Sw(:)); Shw = double(Shw(:));
assert(~isempty(Sw) && numel(Shw) == L, 'Invalid secondary path dimensions.');
Shx = zeros(L,1); % estimated path input delay line

% initialize variables
Sy = zeros(size(y));  % secondary path output y'(n)
e = zeros(size(y));   % estimation error e(n)
Wx = zeros(L,1);      % controller input delay line
Ww = zeros(L,1);      % controller weights
Sx = zeros(size(Sw)); % secondary path input delay line
Shy = zeros(L,1);     % filtered reference delay line
Pn = 1/lambda*eye(L); % initial inverse correlation matrix

% perform algorithm
for n = 1:length(y)
    if nargin >= 8 && mod(n, 1024) == 0
        checkpoint();
    end
    Wx = [x(n); Wx(1:L-1)];                 % update controller input vector
    Wy = Ww'*Wx;                            % calculate controller output y(n)
    Sx = [Wy; Sx(1:length(Sx)-1)];          % update secondary path input vector
    Sy(n) = Sw'*Sx;                         % calculate secondary path output y'(n)
    Shx = [x(n); Shx(1:L-1)];               % update estimated path input vector
    Shy = [Shw'*Shx; Shy(1:L-1)];           % update filtered reference vector
    e(n) = y(n)-Sy(n);                      % calculate estimation error
    zn = Pn*Shy;                            % inverse correlation times filtered reference
    Kn = zn/(beta+Shy'*zn);                 % calculate FxRLS gain
    Pn = beta^-1*Pn-(beta^-1*Kn)*(Shy'*Pn); % update inverse correlation matrix
    Ww = Ww+Kn*e(n);                        % update FxRLS controller weights
end

% calculate output variables
yhat = Sy;     % return secondary path output
if nargout > 1
    se = e.^2; % calculate squared error
end
