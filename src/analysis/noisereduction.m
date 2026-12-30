function Te = noisereduction(s, x, Pw, c, params, sampleName, checkpoint, progress)
% Evaluates noise reduction on speech using the seven filters.
%
% Inputs:
%   s          : [Nx1] clean speech or recorded audio signal
%   x          : [Mx1] reference noise signal x(n)
%   Pw         : [Px1] primary path coefficients
%   c          : [struct] file paths and output filenames
%   params     : [struct] general and noise reduction parameters
%   sampleName : [char] name of the selected speech sample
%   checkpoint : [function handle] cancellation callback
%   progress   : [function handle] callback accepting a status message
%
% Outputs:
%   Te : [7-row table] filter parameters, residual MSE, SNR and noise reduction
%
% Uses the common length of both signals and saves the results and plots.

mode = params.noise_reduction;
general = params.general;
play = mode.audio_playback;
fs = general.sample_rate;
T = min(numel(s), numel(x));
if numel(s) ~= numel(x), progress(sprintf('Speech and noise lengths differ. Using %d samples.', T)); end
s = double(s(1:T)); s = s(:);
x = double(x(1:T)); x = x(:) * (mode.noise_intensity/100);
Pw = Pw(:);
fx = filter(Pw,1,x);
d = s+fx;
tv = (0:T-1)/fs;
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

% LMS on white noise - used for filtered algorithms
wn = randn(T,1);      % white noise
yn = filter(Sw,1,wn); % desired signal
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
outputs = nan(T,7);
for k = 1:7
    checkpoint();
    y = applyfilter(methods{k}, x, d, L(k), adaptation(k), mode, general, Sw, estimates{k}, checkpoint);
    if all(isfinite(y)) && all(isfinite((fx-y).^2)), outputs(:,k) = y; end
end
checkpoint();
residual = fx-outputs;
e = residual.^2;
mse = mean(e,1)';
mse(~isfinite(mse)) = NaN;
labels = methods;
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
    repmat({sampleName},7,1), repmat(mode.noise_intensity,7,1), ...
    repmat(inputSNR,7,1), outputSNR, reduction, status, ...
    'VariableNames', {'Method', 'Filter Length', 'Step Size', 'Forgetting Factor', 'MSE', ...
    'Sample', 'Noise Intensity (%)', 'Input SNR (dB)', 'Output SNR (dB)', 'Noise Reduction (dB)', 'Error'});
writetable(Te, fullfile(c.results.path, c.results.noise_reduction));

% apply moving average filter
maL = mode.moving_average_samples; % filter length
e = movmean(e, maL);

% plot
fig4 = plotstyle(4, [1000, 600]);
fig4_cleanup = onCleanup(@() delete(fig4));
ax = axes(fig4);
performance = 10*log10(max(e,realmin));
performance(:,~isfinite(mse)) = NaN;
plot(ax, tv,performance)
title(ax, 'Noisy Speech Performance'); xlabel(ax, 'Time (s)'); ylabel(ax, 'MSE (dB)')
legend(ax, methods, 'Location', 'southoutside', 'Orientation', 'horizontal', 'NumColumns', 7);
fig5 = plotstyle(5, [1000, 600]);
fig5_cleanup = onCleanup(@() delete(fig5));
ax = axes(fig5);
plot(ax, tv,residual)
title(ax, 'Noisy Speech Convergence'); xlabel(ax, 'Time (s)'); ylabel(ax, 'Error')
legend(ax, methods, 'Location', 'southoutside', 'Orientation', 'horizontal', 'NumColumns', 7);
fig6 = plotstyle(6, [1000, 800]);
fig6_cleanup = onCleanup(@() delete(fig6));
selected = find(strcmpi(play, methods),1);
if isempty(selected), selected = find(strcmpi(mode.selected_algorithm, methods),1); end
if isempty(selected), selected = 1; end
if ~isfinite(mse(selected)), selected = find(isfinite(mse),1); end
filtered = nan(size(d));
label = 'Unavailable';
if ~isempty(selected), filtered = d-outputs(:,selected); label = labels{selected}; end
signals = {s, fx, d, filtered};
titles = {'Speech', 'Noise', 'Noisy Speech', ['Filtered Output – ', label]};
hw = min(mode.spectrogram_window,T);   % hamming window size
np = min(mode.spectrogram_overlap,hw-1); % amount of overlap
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
exportgraphics(fig4, fullfile(c.plots.path, c.plots.noise_performance), 'Resolution', 150, 'Padding', 'figure');
checkpoint();
exportgraphics(fig5, fullfile(c.plots.path, c.plots.noise_convergence), 'Resolution', 150, 'Padding', 'figure');
checkpoint();
exportgraphics(fig6, fullfile(c.plots.path, c.plots.noise_comparison), 'Resolution', 150, 'Padding', 'figure');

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
