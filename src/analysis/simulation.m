function Te = simulation(T, N, L, Pw, c, checkpoint, progress, settings)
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
%   settings   : [struct] optional adaptive filter settings
%
% Output:
%   Te : [7x2] table containing the error for each adaptive filter algorithm

% validate inputs
narginchk(5, 8)
if nargin < 6
    checkpoint = @() [];
end
if nargin < 7
    progress = @(~) [];
end
if nargin < 8
    settings = filterparameters('simulation');
else
    settings = filterparameters('simulation', settings);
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
delta = 0.01;    % regularization parameter
lambda = 0.1;    % regularization
Sw = Pw*0.9;     % secondary path weights
mu_wn = 0.1;     % secondary path step size

% compute mean square error for all experiments
for i = 1:N
    checkpoint();
    % initialize parameters
    xn = randn(T,1);     % white noise x(n)
    d = filter(Pw,1,xn); % filtered white noise d(n)

    % LMS on white noise used for filtered algorithms
    wn = randn(T,1);      % white noise
    yn = filter(Sw,1,wn); % desired signal
    [~, ~, Shw] = lms(wn, yn, L, mu_wn, checkpoint);

    % algorithms
    [yW, eW] = wiener(xn, d, L);
    [yLMS, eLMS] = lms(xn, d, L, settings.LMS, checkpoint);
    [yNLMS, eNLMS] = nlms(xn, d, L, settings.NLMS, delta, checkpoint);
    [yRLS, eRLS] = rls(xn, d, L, settings.RLS, lambda, checkpoint);
    [yFxLMS, eFxLMS] = fxlms(xn, d, L, settings.FxLMS, Sw, Shw, [], checkpoint);
    [yFxNLMS, eFxNLMS] = fxnlms(xn, d, L, settings.FxNLMS, Sw, Shw, [], delta, checkpoint);
    [yFxRLS, eFxRLS] = fxrls(xn, d, L, settings.FxRLS, lambda, Sw, Shw, [], checkpoint);
    errors = errors+[eW,eLMS,eNLMS,eRLS,eFxLMS,eFxNLMS,eFxRLS];

    if floor(5*i/N) > floor(5*(i-1)/N)
        progress(sprintf('Progress: %3d%% (%d/%d)', floor(100*i/N), i, N));
    end
end

checkpoint();

% compute average mean square error for all experiments
mse = errors/N;
assert(all(isfinite(mse(:))), 'Simulation produced nonfinite errors. Review the filter parameters.');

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
ax = axes(fig1);
for i = 1:length(methods)
    plot(ax, 1:T,10*log10(max(mse(:,i),realmin)),style); hold(ax, 'on')
end
hold(ax, 'off')
title(ax, 'Simulation Performance'); xlabel(ax, 'Iterations'); ylabel(ax, 'MSE (dB)')
plotlegend(ax);
fig2 = plotstyle(2, [1000, 600]);
fig2_cleanup = onCleanup(@() delete(fig2));
ax = axes(fig2);
residual = d-[yW,yLMS,yNLMS,yRLS,yFxLMS,yFxNLMS,yFxRLS];
for i = 1:length(methods)
    plot(ax, 1:T,residual(:,i),style); hold(ax, 'on')
end
hold(ax, 'off')
title(ax, 'Simulation Convergence'); xlabel(ax, 'Iterations'); ylabel(ax, 'Error')
plotlegend(ax);

% save figures
exportgraphics(fig1, fullfile(c.plot_path, c.fig1), 'Resolution', 150, 'Padding', 'figure');
checkpoint();
exportgraphics(fig2, fullfile(c.plot_path, c.fig2), 'Resolution', 150, 'Padding', 'figure');
