function Te = simulation(T, N, L, Pw, c, checkpoint, progress, settings)
% Simulates adaptive filters and evaluates their performance
%
% Inputs:
%   T          : [1x1] number of iterations (positive integer)
%   N          : [1x1] number of experiments (positive integer)
%   L          : [1x1 or 1x7] filter lengths in algorithm order
%   Pw         : [Px1] impulse response of the primary path
%   c          : [struct] containing configuration parameters
%   checkpoint : [function handle] optional cancellation callback
%   progress   : [function handle] optional status callback
%
%   settings   : [struct] optional adaptive filter settings
%
% Output:
%   Te : [table] parameters and final MSE for each algorithm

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
validateattributes(L, {'numeric'}, {'vector', 'real', 'integer', 'positive', 'finite', '<=', T});
assert(isscalar(L) || numel(L) == 7, 'Provide one filter length or seven algorithm-specific lengths.');
if isscalar(L), L = repmat(L, 1, 7); end
L = L(:)';
validateattributes(Pw, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
Pw = Pw(:);
assert(isstruct(c), 'config must be a struct.')

% initialize variables
errors = zeros(T,7);
residual = nan(T,7);
failed = false(1,7);
methods = {'Wiener', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'};

% define algorithm parameters
cfg = loadparameterconfig();
delta = cfg.simulation.nlms_regularization;
lambda = cfg.general.rls_regularization;
Sw = Pw*cfg.general.secondary_path_scale;
mu_wn = cfg.general.secondary_path_step_size;

% compute mean square error for all experiments
for i = 1:N
    checkpoint();
    % initialize parameters
    xn = randn(T,1);     % white noise x(n)
    d = filter(Pw,1,xn); % filtered white noise d(n)

    % Estimate the secondary path once per distinct active filtered length.
    wn = randn(T,1);
    yn = filter(Sw,1,wn);
    estimates = cell(1,7);
    for k = 5:7
        if failed(k), continue; end
        previous = find(L(5:k-1) == L(k) & ~failed(5:k-1), 1);
        if isempty(previous)
            [~, ~, estimates{k}] = lms(wn, yn, L(k), mu_wn, checkpoint);
        else
            estimates{k} = estimates{previous+4};
        end
        if any(~isfinite(estimates{k}))
            failed(k) = true;
            errors(:,k) = NaN;
            residual(:,k) = NaN;
        end
    end

    % An unstable algorithm must not discard the other results.
    for k = 1:7
        checkpoint();
        if failed(k), continue; end
        switch k
            case 1
                [y, e] = wiener(xn, d, L(k));
            case 2
                [y, e] = lms(xn, d, L(k), settings.LMS, checkpoint);
            case 3
                [y, e] = nlms(xn, d, L(k), settings.NLMS, delta, checkpoint);
            case 4
                [y, e] = rls(xn, d, L(k), settings.RLS, lambda, checkpoint);
            case 5
                [y, e] = fxlms(xn, d, L(k), settings.FxLMS, Sw, estimates{k}, [], checkpoint);
            case 6
                [y, e] = fxnlms(xn, d, L(k), settings.FxNLMS, Sw, estimates{k}, [], delta, checkpoint);
            case 7
                [y, e] = fxrls(xn, d, L(k), settings.FxRLS, lambda, Sw, estimates{k}, [], checkpoint);
        end
        errors(:,k) = errors(:,k) + e;
        if any(~isfinite(errors(:,k))) || any(~isfinite(y))
            failed(k) = true;
            errors(:,k) = NaN;
            residual(:,k) = NaN;
        else
            residual(:,k) = d-y;
        end
    end

    if floor(5*i/N) > floor(5*(i-1)/N)
        progress(sprintf('Progress: %3d%% (%d/%d)', floor(100*i/N), i, N));
    end
end

checkpoint();

% compute average mean square error for all experiments
mse = errors/N;


% create table
idx = max(1,T-cfg.simulation.mse_tail_samples+1):T; % final 100 iterations
mse_final = mean(mse(idx,:),1)';
mse_final(~isfinite(mse_final)) = NaN;
step = [NaN; settings.LMS; settings.NLMS; NaN; settings.FxLMS; settings.FxNLMS; NaN];
factor = [NaN; NaN; NaN; settings.RLS; NaN; NaN; settings.FxRLS];
status = repmat({''},7,1);
status(~isfinite(mse_final)) = {'Unstable'};

% write table
progress('Saving Simulation Results and Plots...');
Te = table(methods', L(:), step, factor, mse_final, repmat(T,7,1), repmat(N,7,1), status, ...
    'VariableNames', {'Method', 'Filter Length', 'Step Size', 'Forgetting Factor', 'MSE', 'Iterations', 'Experiments', 'Error'});
writetable(Te, fullfile(c.res_path, c.res1));

% plot
style = '-';
if T == 1
    style = 'o'; % show the single sample for each filter
end
performance = 10*log10(max(mse,realmin));
performance(:,failed) = NaN;
fig1 = plotstyle(1, [1000, 600]);
fig1_cleanup = onCleanup(@() delete(fig1));
ax = axes(fig1);
for i = 1:length(methods)
    plot(ax, 1:T,performance(:,i),style); hold(ax, 'on')
end
hold(ax, 'off')
title(ax, 'Simulation Performance'); xlabel(ax, 'Iterations'); ylabel(ax, 'MSE (dB)')
plotlegend(ax);
fig2 = plotstyle(2, [1000, 600]);
fig2_cleanup = onCleanup(@() delete(fig2));
ax = axes(fig2);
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
