function [opt_L, opt_mu] = optpara(T, Nexp, L_vec, mu_vec, Pw, alg, c, checkpoint, progress)
% Finds the optimal filter length and applicable step size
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
% Outputs:
%   opt_L  : [1x1] optimal filter length for the lowest mean squared error (positive integer)
%   opt_mu : [1x1] optimal step size for the lowest mean squared error (NaN if not applicable)

% validate inputs
narginchk(7, 9)
if nargin < 8
    checkpoint = @() [];
end
if nargin < 9
    progress = @(~) [];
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
usesFx = startsWith(algorithm, 'fx');
if usesMu
    validateattributes(mu_vec, {'numeric'}, {'vector', 'real', 'positive', 'finite', 'nonempty'});
    if any(strcmp(algorithm, {'nlms', 'fxnlms'}))
        assert(all(mu_vec < 2), 'Normalized LMS step sizes must be less than 2.');
    end
    assert(numel(unique(mu_vec)) == numel(mu_vec), 'Step sizes must not contain duplicates.');
    mu_vec = mu_vec(:)';
else
    mu_vec = NaN;
end
mse_mat = inf(length(L_vec),length(mu_vec));

% define algorithm parameters
delta = 0.01; % regularization parameter
settings = filterparameters('simulation'); % default forgetting factors
lambda = 0.1; % regularization
Sw = Pw*0.9;  % secondary path weights
mu_wn = 0.1;  % secondary path step size

% compute mean square error for all experiments
for iL = 1:length(L_vec)
    L = L_vec(iL);
    for iMu = 1:length(mu_vec)
        mu = mu_vec(iMu);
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
                    [~, e] = rls(xn, d, L, settings.RLS, lambda, checkpoint);
                case 'fxlms'
                    [~, e] = fxlms(xn, d, L, mu, Sw, Shw, [], checkpoint);
                case 'fxnlms'
                    [~, e] = fxnlms(xn, d, L, mu, Sw, Shw, [], delta, checkpoint);
                case 'fxrls'
                    [~, e] = fxrls(xn, d, L, settings.FxRLS, lambda, Sw, Shw, [], checkpoint);
            end
            errors = errors+e;
        end
        if all(isfinite(errors))
            candidate = mean(errors/Nexp);
            if isfinite(candidate), mse_mat(iL,iMu) = candidate; end
        end
        completed = (iL-1)*length(mu_vec)+iMu;
        total = numel(mse_mat);
        if floor(5*completed/total) > floor(5*(completed-1)/total)
            progress(sprintf('Progress: %3d%% (%d/%d)', floor(100*completed/total), completed, total));
        end
    end
end

checkpoint();

% find the lowest finite mean squared error
[mse_min, idx] = min(mse_mat(:));
assert(isfinite(mse_min), 'No finite result found for the parameter grid.')
[idxL, idxMu] = ind2sub(size(mse_mat), idx);
opt_L = L_vec(idxL);
opt_mu = mu_vec(idxMu);

% write table
progress('Saving Optimization Results and Plot...');
Te = table({alg}, opt_L, opt_mu, 'VariableNames', {'Algorithm', 'Filter Length', 'Step Size'});
writetable(Te, fullfile(c.res_path, c.res2));

% plot
mse_mat(mse_mat == 0) = realmin;
mse_mat(~isfinite(mse_mat)) = NaN;
fig3 = plotstyle(3, [1000, 750]);
fig3_cleanup = onCleanup(@() delete(fig3));
ax = axes(fig3);
if usesMu
    for i = 1:length(L_vec)
        plot(ax, mu_vec,10*log10(mse_mat(i,:)), '-o', 'MarkerSize', 4); hold(ax, 'on')
    end
    plot(ax, opt_mu,10*log10(max(mse_min,realmin)), 'ko', 'MarkerSize', 9, 'LineWidth', 2)
    xlabel(ax, 'Step Size');
    if numel(mu_vec) <= 10, xticks(ax, sort(unique(mu_vec))); end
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
