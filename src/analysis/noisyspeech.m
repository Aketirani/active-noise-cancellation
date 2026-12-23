function Te = noisyspeech(s, x, L, Pw, c, play)
% Noise reduction on noisy speech using different adaptive filters
%
% Inputs:
%   s    : [Nx1] vector of the clean speech signal
%   x    : [Nx1] vector of the reference noise signal
%   L    : [1x1] filter length (positive integer)
%   Pw   : [Px1] impulse response of the primary path
%   c    : [struct] containing configuration parameters
%   play : [string] indicating which audio to play, options are:
%         - none   : play nothing
%         - s      : play clean speech signal
%         - fx     : play filtered noise signal
%         - d      : play noisy speech signal
%         - dfx    : play ideal noise-free signal
%         - w      : play cleaned speech signal obtained using Wiener algorithm
%         - lms    : play cleaned speech signal obtained using LMS algorithm
%         - nlms   : play cleaned speech signal obtained using NLMS algorithm
%         - rls    : play cleaned speech signal obtained using RLS algorithm
%         - fxlms  : play cleaned speech signal obtained using FxLMS algorithm
%         - fxnlms : play cleaned speech signal obtained using FxNLMS algorithm
%         - fxrls  : play cleaned speech signal obtained using FxRLS algorithm
%
% Output:
%   Te : [7x2] table containing the error for each adaptive filter algorithm

% validate inputs
assert(nargin == 6, 'Invalid number of input arguments. The function requires 6 input arguments.')
validateattributes(s, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
validateattributes(x, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
assert(length(s) == length(x), 's and x must have the same length.')
validateattributes(L, {'numeric'}, {'scalar', 'integer', 'positive', 'finite'});
validateattributes(Pw, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
assert(isstruct(c), 'config must be a struct.')
assert(ischar(play) || (isstring(play) && isscalar(play)), 'play must be a string.')
play = char(play);
assert(isrow(play) && any(strcmpi(play, {'none', 's', 'fx', 'd', 'dfx', 'w', 'lms', 'nlms', 'rls', 'fxlms', 'fxnlms', 'fxrls'})), ...
    'play is invalid. It must be one of the following: ''none'', ''s'', ''fx'', ''d'', ''dfx'', ''w'', ''lms'', ''nlms'', ''rls'', ''fxlms'', ''fxnlms'', or ''fxrls''.')

% match signal dimensions
s = s(:);
x = x(:);
Pw = Pw(:);

% initialize parameters
fs = 8000;                 % sample rate
T = length(s);             % number of observations
fx = filter(Pw,1,x);       % filtered noise
d = s+fx;                  % speech + filtered noise d(n)
time = T/fs;               % total time of audio
tv = 0:time/T:time-time/T; % time vector

% define algorithm parameters
mu_LMS = 0.05;  % LMS and NLMS step size
delta = 0.1;    % regularization parameter
beta = 0.997;   % forgetting factor
lambda = 0.1;   % regularization
mu_FxLMS = 0.3; % FxLMS and FxNLMS step size

% LMS on white noise - used for filtered algorithms
Sw = Pw*0.9;          % secondary path weights
wn = randn(T,1);      % white noise
yn = filter(Sw,1,wn); % desired signal
mu_wn = 0.1;          % step size
[~, ~, Shw, Shx] = lms(wn, yn, L, mu_wn);

% algorithms
[yW,eW] = wiener(x, d, L);
[yLMS,eLMS] = lms(x, d, L, mu_LMS);
[yNLMS,eNLMS] = nlms(x, d, L, mu_LMS, delta);
[yRLS,eRLS] = rls(x, d, L, beta, lambda);
[yFxLMS,eFxLMS] = fxlms(x, d, L, mu_FxLMS, Sw, Shw, Shx);
[yFxNLMS,eFxNLMS] = fxnlms(x, d, L, mu_FxLMS, Sw, Shw, Shx, delta);
[yFxRLS,eFxRLS] = fxrls(x, d, L, beta, lambda, Sw, Shw, Shx);

% create table
methods = {'W', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'};
mse = [mean(eW); mean(eLMS); mean(eNLMS); mean(eRLS); mean(eFxLMS); mean(eFxNLMS); mean(eFxRLS)];

% write table
Te = table(methods', mse, 'VariableNames', {'Method', 'Error'});
writetable(Te, fullfile(c.res_path, c.res3));

% play audio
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
    otherwise
        warning('Invalid play option. No audio played.')
end

% apply moving average filter
maL = 100; % filter length
eW = movmean(eW, maL);
eLMS = movmean(eLMS, maL);
eNLMS = movmean(eNLMS, maL);
eRLS = movmean(eRLS, maL);
eFxLMS = movmean(eFxLMS, maL);
eFxNLMS = movmean(eFxNLMS, maL);
eFxRLS = movmean(eFxRLS, maL);

% plot
fig4 = plotstyle(4, [1000, 600]);
plot(tv,10*log10(eW),tv,10*log10(eLMS),tv,10*log10(eNLMS),tv,10*log10(eRLS),...
    tv,10*log10(eFxLMS),tv,10*log10(eFxNLMS),tv,10*log10(eFxRLS))
title('Noisy Speech Performance'); xlabel('Time (s)'); ylabel('MSE (dB)')
plotlegend(gca);
fig5 = plotstyle(5, [1000, 600]);
plot(tv,fx-yW, tv,fx-yLMS,tv,fx-yNLMS,tv,fx-yRLS,...
    tv,fx-yFxLMS,tv,fx-yFxNLMS,tv,fx-yFxRLS)
title('Noisy Speech Convergence'); xlabel('Time (s)'); ylabel('Error')
plotlegend(gca);
fig6 = plotstyle(6, [1000, 800]);
signals = {s, fx, d, d-yFxRLS};
titles = [{'Speech'},{'Noise'},{'Noisy Speech'},{'Filtered Output'}];
hw = 256; % hamming window size
np = 50;  % amount of overlap
layout = tiledlayout(4, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
ax = gobjects(length(signals), 1);
peak = -Inf;
for i = 1:length(signals)
    ax(i) = nexttile(layout);
    [S, F, ts] = spectrogram(signals{i}, hw, np, [], fs);
    magnitude = 20*log10(abs(S));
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
print(fig4, fullfile(c.plot_path, c.fig4), '-dpng', '-r150');
print(fig5, fullfile(c.plot_path, c.fig5), '-dpng', '-r150');
print(fig6, fullfile(c.plot_path, c.fig6), '-dpng', '-r150');
