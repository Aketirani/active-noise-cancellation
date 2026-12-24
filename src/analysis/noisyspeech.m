function Te = noisyspeech(s, x, L, Pw, c, play, checkpoint, progress)
% Noise reduction on noisy speech using different adaptive filters
%
% Inputs:
%   s          : [Nx1] vector of the clean speech signal
%   x          : [Nx1] vector of the reference noise signal
%   L          : [1x1] filter length (positive integer)
%   Pw         : [Px1] impulse response of the primary path
%   c          : [struct] containing configuration parameters
%   play       : [string] indicating which audio to play, options are:
%                - none   : play nothing
%                - s      : play clean speech signal
%                - fx     : play filtered noise signal
%                - d      : play noisy speech signal
%                - dfx    : play ideal noise-free signal
%                - w      : play cleaned speech signal obtained using Wiener algorithm
%                - lms    : play cleaned speech signal obtained using LMS algorithm
%                - nlms   : play cleaned speech signal obtained using NLMS algorithm
%                - rls    : play cleaned speech signal obtained using RLS algorithm
%                - fxlms  : play cleaned speech signal obtained using FxLMS algorithm
%                - fxnlms : play cleaned speech signal obtained using FxNLMS algorithm
%                - fxrls  : play cleaned speech signal obtained using FxRLS algorithm
%   checkpoint : [function handle] optional cancellation callback
%   progress   : [function handle] optional status callback
%
% Output:
%   Te : [7x2] table containing the error for each adaptive filter algorithm

% validate inputs
narginchk(6, 8)
if nargin < 7
    checkpoint = @() [];
end
if nargin < 8
    progress = @(~) [];
end
validateattributes(s, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
validateattributes(x, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
validateattributes(L, {'numeric'}, {'scalar', 'integer', 'positive', 'finite'});
validateattributes(Pw, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
assert(isstruct(c), 'config must be a struct.')
assert(ischar(play) || (isstring(play) && isscalar(play)), 'play must be a string.')
play = char(play);
assert(isrow(play) && any(strcmpi(play, {'none', 's', 'fx', 'd', 'dfx', 'w', 'lms', 'nlms', 'rls', 'fxlms', 'fxnlms', 'fxrls'})), ...
    'play is invalid. It must be one of the following: ''none'', ''s'', ''fx'', ''d'', ''dfx'', ''w'', ''lms'', ''nlms'', ''rls'', ''fxlms'', ''fxnlms'', or ''fxrls''.')

% match signal dimensions
T = min(numel(s),numel(x));
if numel(s) ~= numel(x)
    warning('Speech and noise lengths differ. Using the first %d samples.', T)
end
s = double(s(1:T)); s = s(:);
x = double(x(1:T)); x = x(:);
Pw = Pw(:);
assert(T >= 2 && L <= T, 'Signals must contain at least two samples and at least L samples.')

% initialize parameters
fs = c.fs;           % sample rate
validateattributes(fs, {'numeric'}, {'scalar', 'real', 'finite', 'positive'});
fx = filter(Pw,1,x); % filtered noise
d = s+fx;            % speech + filtered noise d(n)
tv = (0:T-1)/fs;     % time vector

% define algorithm parameters
mu_LMS = 0.05;   % LMS and NLMS step size
delta = 0.1;     % regularization parameter
beta = 0.997;    % forgetting factor
lambda = 0.1;    % regularization
mu_FxLMS = 0.3;  % FxLMS step size
mu_FxNLMS = 0.1; % FxNLMS step size

% LMS on white noise - used for filtered algorithms
Sw = Pw*0.9;          % secondary path weights
wn = randn(T,1);      % white noise
yn = filter(Sw,1,wn); % desired signal
mu_wn = 0.1;          % step size
[~, ~, Shw, Shx] = lms(wn, yn, L, mu_wn, checkpoint);

% algorithms
checkpoint();
yW = wiener(x, d, L);
checkpoint();
yLMS = lms(x, d, L, mu_LMS, checkpoint);
checkpoint();
yNLMS = nlms(x, d, L, mu_LMS, delta, checkpoint);
checkpoint();
yRLS = rls(x, d, L, beta, lambda, checkpoint);
checkpoint();
yFxLMS = fxlms(x, d, L, mu_FxLMS, Sw, Shw, Shx, checkpoint);
checkpoint();
yFxNLMS = fxnlms(x, d, L, mu_FxNLMS, Sw, Shw, Shx, delta, checkpoint);
checkpoint();
yFxRLS = fxrls(x, d, L, beta, lambda, Sw, Shw, Shx, checkpoint);

checkpoint();

% create table
methods = {'W', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'};
residual = fx-[yW,yLMS,yNLMS,yRLS,yFxLMS,yFxNLMS,yFxRLS];
e = residual.^2; % squared noise-removal error
mse = mean(e,1)';
assert(all(isfinite(mse)), 'Noise reduction produced nonfinite errors. Review the filter parameters.');

% write table
progress('Saving Noisy Speech Results and Plots...');
Te = table(methods', mse, 'VariableNames', {'Method', 'Error'});
writetable(Te, fullfile(c.res_path, c.res3));

% apply moving average filter
maL = 100; % filter length
e = movmean(e, maL);

% plot
fig4 = plotstyle(4, [1000, 600]);
fig4_cleanup = onCleanup(@() delete(fig4));
ax = axes(fig4);
plot(ax, tv,10*log10(max(e,realmin)))
title(ax, 'Noisy Speech Performance'); xlabel(ax, 'Time (s)'); ylabel(ax, 'MSE (dB)')
plotlegend(ax);
fig5 = plotstyle(5, [1000, 600]);
fig5_cleanup = onCleanup(@() delete(fig5));
ax = axes(fig5);
plot(ax, tv,residual)
title(ax, 'Noisy Speech Convergence'); xlabel(ax, 'Time (s)'); ylabel(ax, 'Error')
plotlegend(ax);
fig6 = plotstyle(6, [1000, 800]);
fig6_cleanup = onCleanup(@() delete(fig6));
signals = {s, fx, d, d-yFxRLS};
titles = {'Speech', 'Noise', 'Noisy Speech', 'Filtered Output'};
hw = min(256,T);   % hamming window size
np = min(50,hw-1); % amount of overlap
layout = tiledlayout(fig6, 4, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
ax = gobjects(length(signals), 1);
peak = -Inf;
for i = 1:length(signals)
    ax(i) = nexttile(layout);
    [S, F, ts] = spectrogram(signals{i}, hw, np, [], fs);
    magnitude = 20*log10(max(abs(S),realmin));
    peak = max(peak, max(magnitude(:)));
    imagesc(ax(i), ts, F, magnitude);
    set(ax(i), 'YDir', 'normal');
    grid(ax(i), 'off')
    title(ax(i), titles(i));
    if i < length(signals)
        set(ax(i), 'XTickLabel', []);
    end
end
% use the same magnitude scale for all spectrograms
set(ax, 'CLim', [peak-80, peak]);
linkaxes(ax, 'xy');
colormap(fig6, parula);
cb = colorbar(ax(end));
cb.Layout.Tile = 'east';
cb.Label.String = 'Magnitude (dB)';
xlabel(layout, 'Time (s)');
ylabel(layout, 'Frequency (Hz)');

% save figures
exportgraphics(fig4, fullfile(c.plot_path, c.fig4), 'Resolution', 150, 'Padding', 'figure');
checkpoint();
exportgraphics(fig5, fullfile(c.plot_path, c.fig5), 'Resolution', 150, 'Padding', 'figure');
checkpoint();
exportgraphics(fig6, fullfile(c.plot_path, c.fig6), 'Resolution', 150, 'Padding', 'figure');

checkpoint();

% play audio after saving the results and plots
try
    switch lower(play)
        case 'none'
            % do nothing
        case 's'
            sound(s, fs)
        case 'fx'
            sound(fx, fs)
        case 'd'
            sound(d, fs)
        case 'dfx'
            sound(d-fx, fs)
        case 'w'
            sound(d-yW, fs)
        case 'lms'
            sound(d-yLMS, fs)
        case 'nlms'
            sound(d-yNLMS, fs)
        case 'rls'
            sound(d-yRLS, fs)
        case 'fxlms'
            sound(d-yFxLMS, fs)
        case 'fxnlms'
            sound(d-yFxNLMS, fs)
        case 'fxrls'
            sound(d-yFxRLS, fs)
    end
catch ME
    progress(['Audio playback unavailable: ', ME.message]);
end
