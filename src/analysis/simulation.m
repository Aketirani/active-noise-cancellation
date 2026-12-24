function Te = simulation(T, N, L, Pw, c, checkpoint, progress)
% Simulates adaptive filters and evaluates their performance
%
% Inputs:
%   T          : [1x1] number of iterations (positive integer)
%   N          : [1x1] number of experiments (positive integer)
%   L          : [1x1] filter length (positive integer)
%   Pw         : [Px1] impulse response of the primary path
%   c          : [struct] containing configuration parameters
%   checkpoint : [function handle] optional cancellation callback
%   progress   : [function handle] optional status callback
%
% Output:
%   Te : [7x2] table containing the error for each adaptive filter algorithm

% validate inputs
narginchk(5, 7)
if nargin < 6
    checkpoint = @() [];
end
if nargin < 7
    progress = @(~) [];
end
validateattributes(T, {'numeric'}, {'scalar', 'integer', 'positive', 'finite'});
validateattributes(N, {'numeric'}, {'scalar', 'integer', 'positive', 'finite'});
validateattributes(L, {'numeric'}, {'scalar', 'integer', 'positive', 'finite', '<=', T});
validateattributes(Pw, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
Pw = Pw(:);
assert(isstruct(c), 'config must be a struct.')

% initialize variables
errors = zeros(T,7);

% define algorithm parameters
mu_LMS = 0.05;   % LMS step size
mu_NLMS = 0.5;   % NLMS step size
delta = 0.01;    % regularization parameter
beta = 0.997;    % forgetting factor
lambda = 0.1;    % regularization
mu_FxLMS = 0.1;  % FxLMS step size
mu_FxNLMS = 0.3; % FxNLMS step size

% compute mean square error for all experiments
for i = 1:N
    checkpoint();
    % initialize parameters
    xn = randn(T,1);     % white noise x(n)
    d = filter(Pw,1,xn); % filtered white noise d(n)

    % LMS on white noise used for filtered algorithms
    Sw = Pw*0.9;          % secondary path weights
    wn = randn(T,1);      % white noise
    yn = filter(Sw,1,wn); % desired signal
    mu_wn = 0.1;          % step size
    [~, ~, Shw, Shx] = lms(wn, yn, L, mu_wn);

    % algorithms
    [yW, eW] = wiener(xn, d, L);
    [yLMS, eLMS] = lms(xn, d, L, mu_LMS);
    [yNLMS, eNLMS] = nlms(xn, d, L, mu_NLMS, delta);
    [yRLS, eRLS] = rls(xn, d, L, beta, lambda);
    [yFxLMS, eFxLMS] = fxlms(xn, d, L, mu_FxLMS, Sw, Shw, Shx);
    [yFxNLMS, eFxNLMS] = fxnlms(xn, d, L, mu_FxNLMS, Sw, Shw, Shx, delta);
    [yFxRLS, eFxRLS] = fxrls(xn, d, L, beta, lambda, Sw, Shw, Shx);
    errors = errors+[eW,eLMS,eNLMS,eRLS,eFxLMS,eFxNLMS,eFxRLS];
end

checkpoint();

% compute average mean square error for all experiments
mse = errors/N;

% create table
methods = {'W', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'};
idx = max(1,T-99):T; % final 100 iterations
mse_final = mean(mse(idx,:),1)';

% write table
progress('Saving Simulation Results and Plots...');
Te = table(methods', mse_final, 'VariableNames', {'Method', 'Error'});
writetable(Te, fullfile(c.res_path, c.res1));

% plot
style = '-';
if T == 1
    style = 'o'; % show the single sample for each filter
end
fig1 = plotstyle(1, [1000, 600]);
fig1_cleanup = onCleanup(@() delete(fig1));
for i = 1:length(methods)
    plot(1:T,10*log10(max(mse(:,i),realmin)),style); hold on
end
hold off
title('Simulation Performance'); xlabel('Iterations'); ylabel('MSE (dB)')
plotlegend(gca);
fig2 = plotstyle(2, [1000, 600]);
fig2_cleanup = onCleanup(@() delete(fig2));
residual = d-[yW,yLMS,yNLMS,yRLS,yFxLMS,yFxNLMS,yFxRLS];
for i = 1:length(methods)
    plot(1:T,residual(:,i),style); hold on
end
hold off
title('Simulation Convergence'); xlabel('Iterations'); ylabel('Error')
plotlegend(gca);

% save figures
print(fig1, fullfile(c.plot_path, c.fig1), '-dpng', '-r150');
print(fig2, fullfile(c.plot_path, c.fig2), '-dpng', '-r150');
