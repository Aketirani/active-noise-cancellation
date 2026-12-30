function rec = recorder(c, general, checkpoint)
% Records microphone audio and saves it to the configured data directory.
%
% Inputs:
%   c          : [struct] file paths and recording filename
%   general    : [struct] sampling rate, duration, audio format and playback
%   checkpoint : [function handle] cancellation callback
%
% Outputs:
%   rec : [Nx1] recorded mono audio signal
%
% The signal is saved as a MAT file and optionally played back.

fs = general.sample_rate;
d = general.recording_duration;
assert(audiodevinfo(1) > 0, 'No audio input device found.');
recObj = audiorecorder(fs, general.recording_bits, general.recording_channels);
record(recObj, d);
cleanup = onCleanup(@() stop(recObj));
while isrecording(recObj)
    pause(0.05);
    checkpoint();
end
checkpoint();
rec = mean(getaudiodata(recObj), 2);
rec = rec(1:min(end, round(d*fs)));
assert(numel(rec) >= 2, 'Recording must contain at least two samples.');
if ~isfolder(c.data.path), mkdir(c.data.path); end
save(fullfile(c.data.path, c.data.recording), 'rec');
if general.play_recording
    try
        sound(rec, fs);
    catch ME
        warning('Audio playback unavailable: %s', ME.message);
    end
end
end
