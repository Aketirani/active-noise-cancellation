function rec = recorder(d, c, p, checkpoint)
% Record audio and save it to a file
%
% Inputs:
%   d          : [1x1] recording duration in seconds
%   c          : [struct] containing configuration parameters
%   p          : [0,1] whether to play the recorded audio
%   checkpoint : [function handle] optional cancellation callback
%
% Output:
%   rec : [Nx1] recorded audio data

% validate inputs
validateattributes(d, {'numeric'}, {'scalar', 'real', 'finite', 'positive'});
assert(isstruct(c), 'config must be a struct.')
assert(isscalar(p) && (p == 0 || p == 1), 'play must be 0 or 1.');

% initialize parameters
fs = c.fs; % sample rate
cfg = loadparameterconfig();
bits = cfg.general.recording_bits; % bits per sample
channels = cfg.general.recording_channels;  % audio channels
assert(audiodevinfo(1) > 0, 'No audio input device found on this system.');
recObj = audiorecorder(fs, bits, channels);

% record
disp('Recording Started...');
if nargin < 4
    recordblocking(recObj, d);
else
    checkpoint();
    record(recObj, d);
    recordCleanup = onCleanup(@() stop(recObj));
    while isrecording(recObj)
        pause(0.05);
        checkpoint();
    end
    checkpoint();
end
disp('Recording Finished.');

% save recording
rec = mean(getaudiodata(recObj), 2);
rec = rec(1:min(end, round(d*fs)));
validateattributes(rec, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
assert(numel(rec) >= 2, 'Recording must contain at least two samples.');
save(fullfile(c.data_path, c.data4), 'rec');

% play recording
if p == 1
    try
        sound(rec, fs);
    catch ME
        warning('Audio playback unavailable: %s', ME.message);
    end
end
