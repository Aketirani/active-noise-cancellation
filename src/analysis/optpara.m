function [opt_L, opt_mu] = optpara(T, Nexp, L_vec, mu_vec, Pw, alg, c)
% Finds the optimal filter length and step size
%
% Inputs:
%   T      : [1x1] number of iterations (positive integer)
%   Nexp   : [1x1] number of experiments (positive integer)
%   L_vec  : [1xM] filter length vector (positive integers)
%   mu_vec : [1xN] step size vector (positive scalars)
%   Pw     : [Px1] impulse response of the primary path
%   alg    : [char] algorithm type
%   c      : [struct] containing configuration parameters
%
% Outputs:
%   opt_L  : [1x1] optimal filter length for the lowest mean squared error (positive integer)
%   opt_mu : [1x1] optimal step size for the lowest mean squared error (positive scalar)

% validate inputs
assert(nargin == 7, 'Invalid number of input arguments. The function requires 7 input arguments.')
validateattributes(T, {'numeric'}, {'scalar', 'integer', 'positive', 'finite'});
validateattributes(Nexp, {'numeric'}, {'scalar', 'integer', 'positive', 'finite'});
validateattributes(L_vec, {'numeric'}, {'vector', 'integer', 'positive', 'finite', 'nonempty'});
validateattributes(mu_vec, {'numeric'}, {'vector', 'real', 'positive', 'finite', 'nonempty'});
L_vec = L_vec(:)';
mu_vec = mu_vec(:)';
assert(isstruct(c), 'config must be a struct.')
assert(ischar(alg) || (isstring(alg) && isscalar(alg)), 'alg must be an algorithm name.')
alg = char(alg);
assert(isrow(alg) && any(strcmpi(alg, {'w', 'lms', 'nlms', 'rls', 'fxlms', 'fxnlms', 'fxrls'})), ...
    'Unsupported algorithm. Choose W, LMS, NLMS, RLS, FxLMS, FxNLMS or FxRLS.')
validateattributes(Pw, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
Pw = Pw(:);

% initialize parameters
mse_mat = zeros(length(L_vec),length(mu_vec)); % reserve memory

% define algorithm parameters
delta = 0.01;   % regularization parameter
beta = 0.997;   % forgetting factor
lambda = 0.1;   % regularization

% compute mean square error for all experiments
for iL = 1:length(L_vec)
    L = L_vec(iL);
    for iMu = 1:length(mu_vec)
        mu = mu_vec(iMu);
        e = zeros(T,Nexp);    % reserve memory
        for i = 1:Nexp
            % initialize parameters
            xn = randn(T,1);      % white noise x(n)
            d = filter(Pw,1,xn);  % filtered white noise d(n)

            % LMS on white noise used for filtered algorithms
            wn = randn(T,1);      % preserve the random sequence for all algorithms
            if startsWith(lower(alg),'fx')
                Sw = Pw*0.9;          % secondary path weights
                yn = filter(Sw,1,wn); % desired signal
                mu_wn = 0.1;          % step size
                [~, ~, Shw, Shx] = lms(wn, yn, L, mu_wn);
            end

            % algorithms
            if strcmpi(alg,'w')
                [~, e(:,i)] = wiener(xn, d, L);
            elseif strcmpi(alg,'lms')
                [~, e(:,i)] = lms(xn, d, L, mu);
            elseif strcmpi(alg,'nlms')
                [~, e(:,i)] = nlms(xn, d, L, mu, delta);
            elseif strcmpi(alg,'rls')
                [~, e(:,i)] = rls(xn, d, L, beta, lambda);
            elseif strcmpi(alg,'fxlms')
                [~, e(:,i)] = fxlms(xn, d, L, mu, Sw, Shw, Shx);
            elseif strcmpi(alg,'fxnlms')
                [~, e(:,i)] = fxnlms(xn, d, L, mu, Sw, Shw, Shx, delta);
            elseif strcmpi(alg,'fxrls')
                [~, e(:,i)] = fxrls(xn, d, L, beta, lambda, Sw, Shw, Shx);
            end
        end
        mse = sum(e,2)/Nexp;
        mse_mat(iL,iMu) = mean(mse);
    end
end

% find the value of the lowest mean square error and its index
[mse_min_v, idx_v] = min(min(mse_mat, [], 1));

% find the filter belonging to the lowest mean square error and its index
[~, idx_f] = min(mse_mat, [], 1);
opt_L = L_vec(idx_f(idx_v));
opt_mu = mu_vec(idx_v);

% write table
Te = table({alg}, opt_L, opt_mu, 'VariableNames', {'Algorithm', 'Filter Length', 'Step Size'});
writetable(Te, fullfile(c.res_path, c.res2));

% plot
fig3 = plotstyle(3, [1000, 750]);
for i = 1:length(L_vec)
    plot(mu_vec,10*log10(mse_mat(i,:)), '-o', 'MarkerSize', 4); hold on
end
plot(mu_vec(idx_v),10*log10(mse_min_v), 'ko', 'MarkerSize', 9, 'LineWidth', 2)
hold off
title(['Parameter Optimization - ', alg]); xlabel('Step Size'); ylabel('MSE (dB)')
xticks(mu_vec); ylim('padded');
plotlegend(gca, [strcat('L=', cellstr(num2str(L_vec'))); 'Optimal']);

% save figure
print(fig3, fullfile(c.plot_path, c.fig3), '-dpng', '-r150');
