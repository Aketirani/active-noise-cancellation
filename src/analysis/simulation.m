function Te = simulation(T, N, L, Pw, c)
% Simulates adaptive filters and evaluates their performance
%
% Inputs:
%   T  : [1x1] number of iterations (positive integer)
%   N  : [1x1] number of experiments (positive integer)
%   L  : [1x1] filter length (positive integer)
%   Pw : [Px1] impulse response of the primary path
%   c  : [struct] containing configuration parameters
%
% Output:
%   Te : [7x2] table containing the error for each adaptive filter algorithm

% validate inputs
assert(nargin == 5, 'Invalid number of input arguments. The function requires 5 input arguments.')
validateattributes(T, {'numeric'}, {'scalar', 'integer', 'positive', 'finite'});
validateattributes(N, {'numeric'}, {'scalar', 'integer', 'positive', 'finite'});
validateattributes(L, {'numeric'}, {'scalar', 'integer', 'positive', 'finite', '<=', T});
validateattributes(Pw, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
Pw = Pw(:);
assert(isstruct(c), 'config must be a struct.')

% initialize variables
[eW, eLMS, eNLMS, eRLS, eFxLMS, eFxNLMS, eFxRLS] = deal(zeros(T,N));

% define algorithm parameters
mu_LMS = 0.05;    % LMS step size
mu_NLMS = 0.5;    % NLMS step size
delta = 0.01;     % regularization parameter
beta = 0.997;     % forgetting factor
lambda = 0.1;     % regularization
mu_FxLMS = 0.1;   % FxLMS step size
mu_FxNLMS = 0.3;  % FxNLMS step size

% compute mean square error for all experiments
for i = 1:N
    % initialize parameters
    xn = randn(T,1);      % white noise x(n)
    d = filter(Pw,1,xn);  % filtered white noise d(n)

    % LMS on white noise used for filtered algorithms
    Sw = Pw*0.9;          % secondary path weights
    wn = randn(T,1);      % white noise
    yn = filter(Sw,1,wn); % desired signal
    mu_wn = 0.1;          % step size
    [~, ~, Shw, Shx] = lms(wn, yn, L, mu_wn);

    % algorithms
    [yW, eW(:,i)] = wiener(xn, d, L);
    [yLMS, eLMS(:,i)] = lms(xn, d, L, mu_LMS);
    [yNLMS, eNLMS(:,i)] = nlms(xn, d, L, mu_NLMS, delta);
    [yRLS, eRLS(:,i)] = rls(xn, d, L, beta, lambda);
    [yFxLMS, eFxLMS(:,i)] = fxlms(xn, d, L, mu_FxLMS, Sw, Shw, Shx);
    [yFxNLMS, eFxNLMS(:,i)] = fxnlms(xn, d, L, mu_FxNLMS, Sw, Shw, Shx, delta);
    [yFxRLS, eFxRLS(:,i)] = fxrls(xn, d, L, beta, lambda, Sw, Shw, Shx);
end

% compute average mean square error for all experiments
mse_w = sum(eW,2)/N;
mse_lms = sum(eLMS,2)/N;
mse_nlms = sum(eNLMS,2)/N;
mse_rls = sum(eRLS,2)/N;
mse_fxlms = sum(eFxLMS,2)/N;
mse_fxnlms = sum(eFxNLMS,2)/N;
mse_fxrls = sum(eFxRLS,2)/N;

% create table
methods = {'W', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'};
idx = max(1,T-99):T; % final 100 iterations
mse = mean([mse_w(idx), mse_lms(idx), mse_nlms(idx), mse_rls(idx), ...
    mse_fxlms(idx), mse_fxnlms(idx), mse_fxrls(idx)],1)';

% write table
Te = table(methods', mse, 'VariableNames', {'Method', 'Error'});
writetable(Te, fullfile(c.res_path, c.res1));

% plot
fig1 = plotstyle(1, [1000, 600]);
plot(1:T,10*log10(mse_w),1:T,10*log10(mse_lms),1:T,10*log10(mse_nlms),1:T,10*log10(mse_rls),...
    1:T,10*log10(mse_fxlms),1:T,10*log10(mse_fxnlms),1:T,10*log10(mse_fxrls))
title('Simulation Performance'); xlabel('Iterations'); ylabel('MSE (dB)')
plotlegend(gca);
fig2 = plotstyle(2, [1000, 600]);
plot(1:T,d-yW,1:T,d-yLMS,1:T,d-yNLMS,1:T,d-yRLS,...
    1:T,d-yFxLMS,1:T,d-yFxNLMS,1:T,d-yFxRLS)
title('Simulation Convergence'); xlabel('Iterations'); ylabel('Error')
plotlegend(gca);

% save figures
print(fig1, fullfile(c.plot_path, c.fig1), '-dpng', '-r150');
print(fig2, fullfile(c.plot_path, c.fig2), '-dpng', '-r150');
