function anc(modes, params, c, progress, checkpoint)
% Runs the active noise cancellation experiments and records execution logs.
%
% Inputs:
%   modes      : [1x4 logical] selected execution modes
%                [simulation, optimization, noise reduction, record audio]
%   params     : [struct] general and independent experiment parameters
%   c          : [struct] file paths and output filenames
%   progress   : [function handle] callback accepting a status message
%   checkpoint : [function handle] cancellation callback
%
% Outputs:
%   None. Results, plots, recordings and logs are saved to configured paths.
%
% A requested recording is made before noise reduction.

g = params.general;
previousRng = rng;
rngCleanup = onCleanup(@() rng(previousRng));
for folder = {c.logs.path, c.results.path, c.plots.path}
    if ~isfolder(folder{1}), mkdir(folder{1}); end
end

% Save each experiment in a temporary folder until it completes.
temporary = tempname;
mkdir(temporary);
outputCleanup = onCleanup(@() rmdir(temporary, 's'));
staged = c;
staged.results.path = fullfile(temporary, 'results');
staged.plots.path = fullfile(temporary, 'plots');
mkdir(staged.results.path);
mkdir(staged.plots.path);

started = datetime('now', 'TimeZone', 'local', 'Format', 'dd-MMM-yyyy HH:mm:ss');
logDate = started;
logDate.Format = c.logs.date_format;
logFile = fopen(fullfile(c.logs.path, [c.logs.filename_prefix char(logDate) c.logs.file_extension]), 'a');
assert(logFile ~= -1, 'Unable to open execution log.');
logCleanup = onCleanup(@() fclose(logFile));
runTimer = tic;
section = 0;
sectionTimer = [];
methods = {'Wiener', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'};

try
    banner('ACTIVE NOISE CANCELLATION');
    field('Started', char(started));
    beginSection('Data and Parameters');
    field('Sampling rate', sprintf('%d Hz', g.sample_rate));
    if any(modes(1:3))
        data = load(fullfile(c.data.path, c.data.primary_path), 'bpir');
        validateattributes(data.bpir, {'numeric'}, {'real','vector','finite','nonempty'});
        path = data.bpir(:);
        field('Primary path taps', num2str(numel(path)));
    end
    if modes(3)
        data = load(fullfile(c.data.path, c.data.noise), 'noise');
        noise = data.noise;
        validateattributes(noise, {'numeric'}, {'real','vector','finite','nonempty'});
        field('Noise samples', num2str(numel(noise)));
        if ~modes(4)
            sampleName = params.noise_reduction.speech_sample;
            if strcmp(sampleName, 'rec')
                data = load(fullfile(c.data.path, c.data.example_recording), 'rec');
                speech = data.rec;
            else
                data = load(fullfile(c.data.path, c.data.speech), 'speech');
                speech = data.speech;
            end
            validateattributes(speech, {'numeric'}, {'real','vector','finite','nonempty'});
            field('Speech samples', num2str(numel(speech)));
        end
    end
    endSection();

    if modes(1)
        beginSection('Simulate Filters');
        rng(g.matlab_seed, 'twister');
        s = params.simulation;
        field('Iterations', num2str(s.iterations));
        field('Experiments', num2str(s.experiments));
        reportFilters(s);
        results = simulation(path, staged, params, checkpoint, @report);
        publishResults();
        reportResults(results);
        endSection();
    end
    if modes(2)
        beginSection('Optimize Parameters');
        rng(g.matlab_seed, 'twister');
        o = params.optimization;
        key = lower(o.algorithm);
        field('Algorithm', o.algorithm);
        field('Iterations', num2str(o.iterations));
        field('Experiments', num2str(o.experiments));
        lengths = o.([key '_filter_lengths']);
        field('Filter lengths', mat2str(lengths));
        candidates = 1;
        if endsWith(key, 'lms')
            candidates = o.([key '_step_sizes']);
            field('Step sizes', mat2str(candidates));
        elseif endsWith(key, 'rls')
            candidates = o.([key '_forgetting_factors']);
            field('Forgetting factors', mat2str(candidates));
        end
        field('Parameter combinations', num2str(numel(lengths)*numel(candidates)));
        [L, mu, beta] = optimization(path, staged, params, checkpoint, @report);
        publishResults();
        field('Optimal filter length', num2str(L));
        if isfinite(mu), field('Optimal step size', num2str(mu)); end
        if isfinite(beta), field('Optimal forgetting factor', num2str(beta)); end
        endSection();
    end
    if modes(4)
        beginSection('Record Audio');
        field('Recording duration', sprintf('%g s', g.recording_duration));
        field('Audio playback', num2str(g.play_recording));
        report('Recording audio...');
        speech = recorder(c, g, checkpoint);
        sampleName = 'New recording';
        field('Recorded samples', num2str(numel(speech)));
        report('Recording saved.');
        endSection();
    end
    if modes(3)
        beginSection('Noise Reduction');
        rng(g.matlab_seed, 'twister');
        n = params.noise_reduction;
        field('Speech sample', sampleName);
        field('Noise intensity', sprintf('%g%%', n.noise_intensity));
        field('Audio playback', n.audio_playback);
        reportFilters(n);
        results = noisereduction(speech, noise, path, staged, params, sampleName, checkpoint, @report);
        publishResults();
        reportResults(results);
        endSection();
    end
    checkpoint();
    summary('Completed');
catch ME
    if strcmp(ME.identifier, 'ANC:Stopped')
        emit(ME.message);
        summary('Stopped');
    else
        emit(['Error: ', ME.message]);
        summary('Failed');
    end
    rethrow(ME);
end

    % Only publish outputs after the experiment and all exports finish.
    function publishResults()
        checkpoint();
        for folder = {'results', 'plots'}
            key = folder{1};
            files = dir(fullfile(staged.(key).path, '*'));
            for i = find(~[files.isdir])
                movefile(fullfile(files(i).folder, files(i).name), c.(key).path, 'f');
            end
        end
    end

    function reportFilters(mode)
        for k = 1:numel(methods)
            key = lower(methods{k});
            field([methods{k} ' filter length'], num2str(mode.([key '_filter_length'])));
            if endsWith(key, 'lms')
                field([methods{k} ' step size'], num2str(mode.([key '_step_size'])));
            elseif endsWith(key, 'rls')
                field([methods{k} ' forgetting factor'], num2str(mode.([key '_forgetting_factor'])));
            end
        end
    end

    function beginSection(name)
        section = section + 1;
        sectionTimer = tic;
        report('');
        report(sprintf('[%02d] %s', section, upper(name)));
        report(repmat('-',1,60));
    end

    function endSection()
        field('Duration', durationText(toc(sectionTimer)));
    end

    function reportResults(results)
        report('');
        report(sprintf('%-24s%s', 'Method', 'MSE'));
        for i = 1:height(results)
            if isfinite(results.MSE(i))
                report(sprintf('%-24s%.6e', results.Method{i}, results.MSE(i)));
            else
                report(sprintf('%-24s%s', results.Method{i}, 'Unstable'));
            end
        end
        stable = find(isfinite(results.MSE));
        if isempty(stable)
            field('Best method', 'None (unstable)');
        else
            [~, best] = min(results.MSE(stable));
            field('Best method', results.Method{stable(best)});
        end
    end

    function summary(status)
        emit('');
        banner('EXECUTION SUMMARY');
        emit(repmat('-',1,60));
        emit(sprintf('%-24s: %s', 'Total execution time', durationText(toc(runTimer))));
        emit(sprintf('%-24s: %s', 'Finished', char(datetime('now', 'TimeZone', 'local', 'Format', 'dd-MMM-yyyy HH:mm:ss'))));
        emit(sprintf('%-24s: %s', 'Status', status));
        emit(repmat('=',1,60));
    end

    function banner(title)
        line = repmat('=',1,60);
        emit(line);
        emit([repmat(' ',1,floor((60-numel(title))/2)), title]);
        emit(line);
    end

    function field(label, value)
        report(sprintf('%-24s: %s', label, value));
    end

    function report(message)
        checkpoint();
        if startsWith(message, 'Saving '), emit(''); end
        emit(message);
    end

    function emit(message)
        fprintf(logFile, '%s\n', message);
        progress(message);
    end
end

function text = durationText(seconds)
seconds = floor(seconds);
text = sprintf('%02d:%02d:%02d', floor(seconds/3600), mod(floor(seconds/60),60), mod(seconds,60));
end
