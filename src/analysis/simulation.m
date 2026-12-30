function Te = simulation(Pw, c, params, checkpoint, progress)
% Simulates and compares the seven filters using identical trial signals.
%
% Inputs:
%   Pw         : [Px1] primary path coefficients
%   c          : [struct] file paths and output filenames
%   params     : [struct] general and simulation parameters
%   checkpoint : [function handle] cancellation callback
%   progress   : [function handle] callback accepting a status message
%
% Outputs:
%   Te : [7-row table] filter parameters, mean squared error and experiment settings
%
% The squared error is averaged across experiments. The reported MSE uses
% the configured final iterations. Results and convergence plots are saved.

mode = params.simulation;
general = params.general;
T = mode.iterations;
N = mode.experiments;
Pw = Pw(:);
errors = zeros(T,7);
residual = nan(T,7);
failed = false(1,7);
methods = {'Wiener', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'};
L = zeros(1,7);
step = nan(7,1);
factor = nan(7,1);
for k = 1:7
    key = lower(methods{k});
    L(k) = mode.([key '_filter_length']);
    if endsWith(key, 'lms'), step(k) = mode.([key '_step_size']); end
    if endsWith(key, 'rls'), factor(k) = mode.([key '_forgetting_factor']); end
end
adaptation = step;
adaptation([4 7]) = factor([4 7]);
assert(all(L <= T) && T >= 2, 'Signals must contain at least L samples.');
Sw = Pw*general.secondary_path_scale;
mu_wn = general.secondary_path_step_size;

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
            [training, ~, estimates{k}] = lms(wn, yn, L(k), mu_wn, checkpoint);
            if any(~isfinite(training) | abs(training) > general.max_filter_output)
                estimates{k} = nan(L(k),1);
            end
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
        [y, e] = applyfilter(methods{k}, xn, d, L(k), adaptation(k), mode, general, Sw, estimates{k}, checkpoint);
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
idx = max(1,T-mode.mse_tail_samples+1):T; % configured final iterations
mse_final = mean(mse(idx,:),1)';
mse_final(~isfinite(mse_final)) = NaN;

% write table
progress('Saving Simulation Results and Plots...');
Te = table(methods', L(:), step, factor, mse_final, repmat(T,7,1), repmat(N,7,1), ...
    'VariableNames', {'Method', 'Filter Length', 'Step Size', 'Forgetting Factor', 'MSE', 'Iterations', 'Experiments'});
writetable(Te, fullfile(c.results.path, c.results.simulation));

% plot
performance = 10*log10(max(mse,realmin));
performance(:,failed) = NaN;
fig1 = plotstyle(1, [1000, 600]);
fig1_cleanup = onCleanup(@() delete(fig1));
ax = axes(fig1);
plot(ax, 1:T, performance)
title(ax, 'Simulation Performance'); xlabel(ax, 'Iterations'); ylabel(ax, 'MSE (dB)')
legend(ax, methods, 'Location', 'southoutside', 'Orientation', 'horizontal', 'NumColumns', 7);
fig2 = plotstyle(2, [1000, 600]);
fig2_cleanup = onCleanup(@() delete(fig2));
ax = axes(fig2);
plot(ax, 1:T, residual)
title(ax, 'Simulation Convergence'); xlabel(ax, 'Iterations'); ylabel(ax, 'Error')
legend(ax, methods, 'Location', 'southoutside', 'Orientation', 'horizontal', 'NumColumns', 7);

% save figures
exportgraphics(fig1, fullfile(c.plots.path, c.plots.simulation_performance), 'Resolution', 150, 'Padding', 'figure');
checkpoint();
exportgraphics(fig2, fullfile(c.plots.path, c.plots.simulation_convergence), 'Resolution', 150, 'Padding', 'figure');
