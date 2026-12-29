function [opt_L, opt_mu, opt_beta] = optpara(T, Nexp, L_vec, mu_vec, Pw, alg, c, checkpoint, progress, beta_vec)
% Finds the optimal filter length and applicable step size or forgetting factor
%
% Inputs:
%   T          : [1x1] number of iterations (positive integer)
%   Nexp       : [1x1] number of experiments (positive integer)
%   L_vec      : [1xM] filter length vector (positive integers)
%   mu_vec     : [1xN] step size vector (positive scalars)
%   Pw         : [Px1] impulse response of the primary path
%   alg        : [char] algorithm type
%   c          : [struct] containing configuration parameters
%   checkpoint : [function handle] optional cancellation callback
%   progress   : [function handle] optional status callback
%
%   beta_vec   : [1xN] optional forgetting factors (0 < beta < 1)
%
% Outputs:
%   opt_L  : [1x1] optimal filter length for the lowest mean squared error (positive integer)
%   opt_mu : [1x1] optimal step size (NaN if not applicable)
%   opt_beta : [1x1] optimal forgetting factor (NaN if not applicable)

% validate inputs
narginchk(7, 10)
if nargin < 8
    checkpoint = @() [];
end
if nargin < 9
    progress = @(~) [];
end
if nargin < 10
    defaults = defaultparameters();
    beta_vec = defaults.optimization.beta_vec;
    if strcmpi(alg, "RLS"), beta_vec = defaults.optimization.grids.RLS.beta_vec; end
    if strcmpi(alg, "FxRLS"), beta_vec = defaults.optimization.grids.FxRLS.beta_vec; end
end
validateattributes(T, {'numeric'}, {'scalar', 'integer', 'positive', 'finite'});
validateattributes(Nexp, {'numeric'}, {'scalar', 'integer', 'positive', 'finite'});
validateattributes(L_vec, {'numeric'}, {'vector', 'integer', 'positive', 'finite', 'nonempty', '<=', T});
assert(numel(unique(L_vec)) == numel(L_vec), 'Filter lengths must not contain duplicates.');
L_vec = L_vec(:)';
assert(isstruct(c), 'config must be a struct.')
assert(ischar(alg) || (isstring(alg) && isscalar(alg)), 'alg must be an algorithm name.')
alg = char(alg);
assert(isrow(alg) && any(strcmpi(alg, {'w', 'lms', 'nlms', 'rls', 'fxlms', 'fxnlms', 'fxrls'})), ...
    'Unsupported algorithm. Choose W, LMS, NLMS, RLS, FxLMS, FxNLMS or FxRLS.')
validateattributes(Pw, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
Pw = Pw(:);

% initialize parameters
algorithm = lower(alg);
usesMu = any(strcmp(algorithm, {'lms', 'nlms', 'fxlms', 'fxnlms'}));
usesBeta = endsWith(algorithm, 'rls');
usesFx = startsWith(algorithm, 'fx');
if usesMu
    validateattributes(mu_vec, {'numeric'}, {'vector', 'real', 'positive', 'finite', 'nonempty'});
    if any(strcmp(algorithm, {'nlms', 'fxnlms'}))
        assert(all(mu_vec < 2), 'Normalized LMS step sizes must be less than 2.');
    end
    assert(numel(unique(mu_vec)) == numel(mu_vec), 'Step sizes must not contain duplicates.');
    candidates = mu_vec(:)';
    parameter_label = 'Step Size';
elseif usesBeta
    validateattributes(beta_vec, {'numeric'}, {'vector', 'real', 'finite', 'positive', '<', 1, 'nonempty'});
    assert(numel(unique(beta_vec)) == numel(beta_vec), 'Forgetting factors must not contain duplicates.');
    candidates = beta_vec(:)';
    parameter_label = 'Forgetting Factor';
else
    candidates = NaN;
    parameter_label = 'Filter Length';
end
mse_mat = inf(length(L_vec),length(candidates));

% define algorithm parameters
cfg = loadparameterconfig();
delta = cfg.optimization.nlms_regularization;
lambda = cfg.general.rls_regularization;
Sw = Pw*cfg.general.secondary_path_scale;
mu_wn = cfg.general.secondary_path_step_size;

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
            if usesFx
                yn = filter(Sw,1,wn); % desired signal
                [~, ~, Shw] = lms(wn, yn, L, mu_wn, checkpoint);
                if any(~isfinite(Shw)), errors(:) = Inf; break; end
            end

            % algorithms
            switch algorithm
                case 'w'
                    [~, e] = wiener(xn, d, L);
                case 'lms'
                    [~, e] = lms(xn, d, L, mu, checkpoint);
                case 'nlms'
                    [~, e] = nlms(xn, d, L, mu, delta, checkpoint);
                case 'rls'
                    [~, e] = rls(xn, d, L, mu, lambda, checkpoint);
                case 'fxlms'
                    [~, e] = fxlms(xn, d, L, mu, Sw, Shw, [], checkpoint);
                case 'fxnlms'
                    [~, e] = fxnlms(xn, d, L, mu, Sw, Shw, [], delta, checkpoint);
                case 'fxrls'
                    [~, e] = fxrls(xn, d, L, mu, lambda, Sw, Shw, [], checkpoint);
            end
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
if strcmpi(label,'W'), label = 'Wiener'; end
Te = table(repmat({label},count,1), gridL(:), step, factor, values, best, ...
    repmat(T,count,1), repmat(Nexp,count,1), status, ...
    'VariableNames', {'Algorithm', 'Filter Length', 'Step Size', 'Forgetting Factor', 'MSE', 'Best', 'Iterations', 'Experiments', 'Error'});
order = reshape(reshape(1:count, size(mse_mat)).', [], 1);
writetable(Te(order,:), fullfile(c.res_path, c.res2));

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
plotlegend(ax, labels);

% save figure
exportgraphics(fig3, fullfile(c.plot_path, c.fig3), 'Resolution', 150, 'Padding', 'figure');
