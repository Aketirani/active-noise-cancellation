function Te = noisyspeech(s, x, L, Pw, c, play, checkpoint, progress, settings, metadata)
% Noise reduction on noisy speech using different adaptive filters
%
% Inputs:
%   s          : [Nx1] vector of the clean speech signal
%   x          : [Nx1] vector of the reference noise signal
%   L          : [1x1] filter length (positive integer)
%   Pw         : [Px1] impulse response of the primary path
%   c          : [struct] containing configuration parameters
%   play       : [string] audio playback: none, s (speech), fx (noise), d (noisy speech),
%                dfx (ideal noise-free), w, lms, nlms, rls, fxlms, fxnlms, fxrls
%   checkpoint : [function handle] optional cancellation callback
%   progress   : [function handle] optional status callback
%
%   settings   : [struct] optional adaptive filter settings
%   metadata   : [struct] optional sample and intensity labels for exported results
%
% Output:
%   Te : [table] settings and residual MSE/SNR for each algorithm

% validate inputs
narginchk(6, 10)
if nargin < 7
    checkpoint = @() [];
end
if nargin < 8
    progress = @(~) [];
end
if nargin < 9
    settings = filterparameters('noise');
else
    settings = filterparameters('noise', settings);
end
if nargin < 10, metadata = struct('sample', 'Custom', 'intensity', NaN); end
validateattributes(s, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
validateattributes(x, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
validateattributes(L, {'numeric'}, {'vector', 'integer', 'positive', 'finite'});
assert(isscalar(L) || numel(L) == 7, 'Provide one or seven filter lengths.');
if isscalar(L), L = repmat(L, 1, 7); end
L = L(:)';
validateattributes(Pw, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
assert(isstruct(c), 'config must be a struct.')
assert(ischar(play) || (isstring(play) && isscalar(play)), 'play must be a string.')
play = char(play);
assert(isrow(play) && any(strcmpi(play, {'none', 's', 'fx', 'd', 'dfx', 'w', 'lms', 'nlms', 'rls', 'fxlms', 'fxnlms', 'fxrls'})), ...
    'Invalid playback signal.')

% match signal dimensions
T = min(numel(s),numel(x));
if numel(s) ~= numel(x)
    warning('Speech and noise lengths differ. Using the first %d samples.', T)
end
s = double(s(1:T)); s = s(:);
x = double(x(1:T)); x = x(:);
Pw = Pw(:);
assert(T >= 2 && all(L <= T), 'Signals must contain at least two samples and at least L samples.')

% initialize parameters
fs = c.fs;           % sample rate
validateattributes(fs, {'numeric'}, {'scalar', 'real', 'finite', 'positive'});
fx = filter(Pw,1,x); % filtered noise
d = s+fx;            % speech + filtered noise d(n)
tv = (0:T-1)/fs;     % time vector

% define algorithm parameters
cfg = loadparameterconfig();
delta = cfg.noise_reduction.nlms_regularization;
lambda = cfg.general.rls_regularization;

% LMS on white noise - used for filtered algorithms
Sw = Pw*cfg.general.secondary_path_scale;
wn = randn(T,1);      % white noise
yn = filter(Sw,1,wn); % desired signal
mu_wn = cfg.general.secondary_path_step_size;
estimates = cell(1,7);
for k = 5:7
    previous = find(L(5:k-1) == L(k), 1);
    if isempty(previous)
        [~, ~, estimates{k}] = lms(wn, yn, L(k), mu_wn, checkpoint);
    else
        estimates{k} = estimates{previous+4};
    end
end

% Evaluate the algorithms independently, including secondary-path failures.
methods = {'W', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'};
outputs = nan(T,7);
for k = 1:7
    checkpoint();
    if k >= 5 && any(~isfinite(estimates{k})), continue; end
    switch k
        case 1
            y = wiener(x, d, L(k));
        case 2
            y = lms(x, d, L(k), settings.LMS, checkpoint);
        case 3
            y = nlms(x, d, L(k), settings.NLMS, delta, checkpoint);
        case 4
            y = rls(x, d, L(k), settings.RLS, lambda, checkpoint);
        case 5
            y = fxlms(x, d, L(k), settings.FxLMS, Sw, estimates{k}, [], checkpoint);
        case 6
            y = fxnlms(x, d, L(k), settings.FxNLMS, Sw, estimates{k}, [], delta, checkpoint);
        case 7
            y = fxrls(x, d, L(k), settings.FxRLS, lambda, Sw, estimates{k}, [], checkpoint);
    end
    if all(isfinite(y)) && all(isfinite((fx-y).^2)), outputs(:,k) = y; end
end
checkpoint();
residual = fx-outputs;
e = residual.^2;
mse = mean(e,1)';
mse(~isfinite(mse)) = NaN;
step = [NaN; settings.LMS; settings.NLMS; NaN; settings.FxLMS; settings.FxNLMS; NaN];
factor = [NaN; NaN; NaN; settings.RLS; NaN; NaN; settings.FxRLS];
labels = methods; labels{1} = 'Wiener';
status = repmat({''},7,1);
status(~isfinite(mse)) = {'Unstable'};
inputMSE = max(mean(fx.^2),1e-20);
speechPower = max(mean(s.^2),1e-20);
inputSNR = 10*log10(speechPower/inputMSE);
outputSNR = 10*log10(speechPower./max(mse,1e-20));
reduction = 10*log10(inputMSE./max(mse,1e-20));
outputSNR(~isfinite(mse)) = NaN;
reduction(~isfinite(mse)) = NaN;
progress('Saving Noisy Speech Results and Plots...');
Te = table(labels', L(:), step, factor, mse, ...
    repmat({metadata.sample},7,1), repmat(metadata.intensity,7,1), ...
    repmat(inputSNR,7,1), outputSNR, reduction, status, ...
    'VariableNames', {'Method', 'Filter Length', 'Step Size', 'Forgetting Factor', 'MSE', ...
    'Sample', 'Noise Intensity (%)', 'Input SNR (dB)', 'Output SNR (dB)', 'Noise Reduction (dB)', 'Error'});
writetable(Te, fullfile(c.res_path, c.res3));

% apply moving average filter
maL = cfg.noise_reduction.moving_average_samples; % filter length
e = movmean(e, maL);

% plot
fig4 = plotstyle(4, [1000, 600]);
fig4_cleanup = onCleanup(@() delete(fig4));
ax = axes(fig4);
performance = 10*log10(max(e,realmin));
performance(:,~isfinite(mse)) = NaN;
plot(ax, tv,performance)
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
selected = find(strcmpi(play, methods),1);
if isempty(selected), selected = 1; end
if ~isfinite(mse(selected)), selected = find(isfinite(mse),1); end
filtered = nan(size(d));
label = 'Unavailable';
if ~isempty(selected), filtered = d-outputs(:,selected); label = labels{selected}; end
signals = {s, fx, d, filtered};
titles = {'Speech', 'Noise', 'Noisy Speech', ['Filtered Output – ', label]};
hw = min(cfg.noise_reduction.spectrogram_window,T);   % hamming window size
np = min(cfg.noise_reduction.spectrogram_overlap,hw-1); % amount of overlap
layout = tiledlayout(fig6, 4, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
ax = gobjects(length(signals), 1);
peak = -Inf;
for i = 1:length(signals)
    ax(i) = nexttile(layout);
    if any(~isfinite(signals{i}))
        title(ax(i), titles{i});
        continue
    end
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
validAxes = ax(cellfun(@(v) all(isfinite(v)), signals));
linkaxes(validAxes, 'xy');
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
        otherwise
            selected = strcmpi(play, methods);
            if any(selected) && all(isfinite(outputs(:,selected)))
                sound(d-outputs(:,selected), fs)
            else
                progress('Selected filter is unstable; playback unavailable.');
            end
    end
catch ME
    progress(['Audio playback unavailable: ', ME.message]);
end
