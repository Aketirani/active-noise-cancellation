function [opt_L, opt_mu, opt_beta] = optimization(Pw, c, params, checkpoint, progress)
% Finds the optimal filter parameters by minimizing mean squared error.
%
% Inputs:
%   Pw         : [Px1] primary path coefficients
%   c          : [struct] file paths and output filenames
%   params     : [struct] general and optimization parameters
%   checkpoint : [function handle] cancellation callback
%   progress   : [function handle] callback accepting a status message
%
% Outputs:
%   opt_L    : [1x1] optimal filter length
%   opt_mu   : [1x1] optimal step size (NaN for Wiener and RLS variants)
%   opt_beta : [1x1] optimal forgetting factor (NaN for Wiener and LMS variants)
%
% Each candidate uses identical trial signals for a fair comparison.
% All candidate results and the optimization plot are saved.

mode = params.optimization;
general = params.general;
T = mode.iterations;
Nexp = mode.experiments;
alg = mode.algorithm;
algorithm = lower(alg);
L_vec = mode.([algorithm '_filter_lengths']);
usesMu = endsWith(algorithm, 'lms');
usesBeta = endsWith(algorithm, 'rls');
usesFx = startsWith(algorithm, 'fx');
if usesMu
    candidates = mode.([algorithm '_step_sizes']);
    parameter_label = 'Step Size';
elseif usesBeta
    candidates = mode.([algorithm '_forgetting_factors']);
    parameter_label = 'Forgetting Factor';
else
    candidates = NaN;
    parameter_label = 'Filter Length';
end
Pw = Pw(:);
Sw = Pw*general.secondary_path_scale;
mu_wn = general.secondary_path_step_size;
mse_mat = inf(numel(L_vec),numel(candidates));

% Give every candidate the same sequence of trial signals.
trialState = rng;
% compute mean square error for all experiments
for iL = 1:length(L_vec)
    L = L_vec(iL);
    for iMu = 1:length(candidates)
        mu = candidates(iMu);
        rng(trialState);
        errors = zeros(T,1);
        for i = 1:Nexp
            checkpoint();
            % initialize parameters
            xn = randn(T,1);     % white noise x(n)
            d = filter(Pw,1,xn); % filtered white noise d(n)

            % LMS on white noise used for filtered algorithms
            wn = randn(T,1); % preserve the random sequence for all algorithms
            Shw = [];
            if usesFx
                yn = filter(Sw,1,wn);
                [~, ~, Shw] = lms(wn, yn, L, mu_wn, checkpoint);
            end
            [~, e] = applyfilter(alg, xn, d, L, mu, mode, general, Sw, Shw, checkpoint);
            errors = errors+e;
            if any(~isfinite(errors)), break; end
        end
        if all(isfinite(errors))
            candidate = mean(errors/Nexp);
            if isfinite(candidate), mse_mat(iL,iMu) = candidate; end
        end
        completed = (iL-1)*length(candidates)+iMu;
        total = numel(mse_mat);
        if floor(5*completed/total) > floor(5*(completed-1)/total)
            progress(sprintf('Progress: %3d%% (%d/%d)', floor(100*completed/total), completed, total));
        end
    end
end

checkpoint();

% find the lowest finite mean squared error
ordered = mse_mat.';
[mse_min, orderedIdx] = min(ordered(:));
assert(isfinite(mse_min), 'No finite result found for the parameter grid.')
[idxMu, idxL] = ind2sub(size(ordered), orderedIdx);
idx = sub2ind(size(mse_mat), idxL, idxMu);
opt_L = L_vec(idxL);
opt_mu = NaN;
opt_beta = NaN;
if usesMu
    opt_mu = candidates(idxMu);
elseif usesBeta
    opt_beta = candidates(idxMu);
end

% write table
progress('Saving Optimization Results and Plot...');
% Include every evaluated combination and identify the winner.
[gridL, gridP] = ndgrid(L_vec, candidates);
count = numel(gridL);
step = nan(count,1); factor = nan(count,1);
if usesMu, step = gridP(:); end
if usesBeta, factor = gridP(:); end
values = mse_mat(:);
status = repmat({''},count,1);
status(~isfinite(values)) = {'Unstable'};
values(~isfinite(values)) = NaN;
best = false(count,1); best(idx) = true;
label = alg;
Te = table(repmat({label},count,1), gridL(:), step, factor, values, best, ...
    repmat(T,count,1), repmat(Nexp,count,1), status, ...
    'VariableNames', {'Algorithm', 'Filter Length', 'Step Size', 'Forgetting Factor', 'MSE', 'Best', 'Iterations', 'Experiments', 'Error'});
order = reshape(reshape(1:count, size(mse_mat)).', [], 1);
writetable(Te(order,:), fullfile(c.results.path, c.results.optimization));

% plot
mse_mat(mse_mat == 0) = realmin;
mse_mat(~isfinite(mse_mat)) = NaN;
fig3 = plotstyle(3, [1000, 750]);
fig3_cleanup = onCleanup(@() delete(fig3));
ax = axes(fig3);
if usesMu || usesBeta
    for i = 1:length(L_vec)
        plot(ax, candidates,10*log10(mse_mat(i,:)), '-o', 'MarkerSize', 4); hold(ax, 'on')
    end
    plot(ax, candidates(idxMu),10*log10(max(mse_min,realmin)), 'ko', 'MarkerSize', 9, 'LineWidth', 2)
    xlabel(ax, parameter_label);
    if numel(candidates) <= 10, xticks(ax, sort(unique(candidates))); end
    labels = [strcat('L=', cellstr(num2str(L_vec'))); 'Optimal'];
else
    plot(ax, L_vec,10*log10(mse_mat), '-o', 'MarkerSize', 4); hold(ax, 'on')
    plot(ax, opt_L,10*log10(max(mse_min,realmin)), 'ko', 'MarkerSize', 9, 'LineWidth', 2)
    xlabel(ax, 'Filter Length');
    if numel(L_vec) <= 10, xticks(ax, sort(unique(L_vec))); end
    labels = {'MSE', 'Optimal'};
end
hold(ax, 'off')
title(ax, ['Parameter Optimization - ', alg]); ylabel(ax, 'MSE (dB)')
ylim(ax, 'padded');
legend(ax, labels, 'Location', 'southoutside', 'Orientation', 'horizontal', 'NumColumns', min(numel(labels), 7));

% save figure
exportgraphics(fig3, fullfile(c.plots.path, c.plots.optimization), 'Resolution', 150, 'Padding', 'figure');
