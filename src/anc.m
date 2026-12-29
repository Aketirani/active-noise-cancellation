function anc(rec_mode, sim_mode, optpara_mode, ns_mode, progress, checkpoint, params, c)
% Active noise cancellation using filtered adaptive algorithms
%
% Inputs:
%   rec_mode     : [boolean] indicating whether to record audio
%   sim_mode     : [boolean] indicating whether to simulate filters
%   optpara_mode : [boolean] indicating whether to optimize parameters
%   ns_mode      : [boolean] indicating whether to perform noise reduction on noisy speech
%   progress     : [function handle] optional callback for status messages
%   checkpoint   : [function handle] optional cancellation callback
%   params       : [struct] optional execution parameters (defaults in parameters.m)
%   c            : [struct] optional configuration (defaults in config.txt)

if nargin < 5
    progress = @(~) [];
end
if nargin < 6
    checkpoint = @() [];
end

% keep graphics hidden throughout execution and restore MATLAB's previous setting
visibility = get(groot, 'DefaultFigureVisible');
figure_cleanup = onCleanup(@() set(groot, 'DefaultFigureVisible', visibility));
set(groot, 'DefaultFigureVisible', 'off');

% Isolate reproducible mode runs without changing the caller's random state.
previousRng = rng;
rngCleanup = onCleanup(@() rng(previousRng));

% initialize execution log and section timers
run_timer = tic;
started_at = datetime('now', 'TimeZone', 'local', 'Format', 'dd-MMM-yyyy HH:mm:ss');
section_names = {};
section_times = [];
active_section = '';
section_timer = [];
log_file = -1;
try
    % read config
    if nargin < 8
        c = loadconfig();
    end
    if ~isfield(c, 'time_zone')
        defaults = loadparameterconfig();
        c.time_zone = defaults.general.time_zone;
    end
    started_at.TimeZone = c.time_zone;

    % create output directories
    if ~isfolder(c.log_path), mkdir(c.log_path); end
    if sim_mode || optpara_mode || ns_mode
        if ~isfolder(c.res_path), mkdir(c.res_path); end
        if ~isfolder(c.plot_path), mkdir(c.plot_path); end
    end
    if rec_mode && ~isfolder(c.data_path), mkdir(c.data_path); end

    % open daily log file
    log_date = started_at;
    log_date.Format = c.log2;
    log_name = fullfile(c.log_path, [c.log1, char(log_date), c.log3]);
    log_file = fopen(log_name, 'a');
    if log_file == -1
        error('Unable to open log file: %s', log_name);
    end
    log_cleanup = onCleanup(@() fclose(log_file));
    banner('ACTIVE NOISE CANCELLATION');
    field('Started', char(started_at));
    report('');

    % load data and initialize parameters
    begin_section('Data and Parameters');
    if nargin < 7
        params = parameters();
    else
        params = parameters(params);
    end
    if sim_mode || optpara_mode || ns_mode
        Pw = load(fullfile(c.data_path, c.data3));
    end
    if ns_mode
        x = load(fullfile(c.data_path, c.data2));
        if ~rec_mode
            if strcmp(params.noise.sample, 'rec')
                s = load(fullfile(c.data_path, c.data5));
                src = s.rec;
            else
                s = load(fullfile(c.data_path, c.data1));
                src = s.speech;
            end
        end
    end
    c.fs = params.general.sample_rate;
    field('Sampling rate', [count_text(c.fs), ' Hz']);
    if ns_mode
        if ~rec_mode
            field('Speech samples', count_text(numel(src)));
        end
        field('Noise samples', count_text(numel(x.noise)));
    end
    if sim_mode || optpara_mode || ns_mode
        field('Primary path taps', count_text(numel(Pw.bpir)));
    end
    report('');
    end_section();

    % run simulate adaptive filters
    if sim_mode
        begin_section('Simulate Filters');
        rng(params.general.matlab_seed, 'twister');
        field('Experiments', count_text(params.simulation.N));
        field('Iterations', count_text(params.simulation.T));
        methods = {'W', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'};
        lengths = cellfun(@(name) params.simulation.lengths.(name), methods);
        for k = 1:numel(methods)
            field([methods{k}, ' filter length'], count_text(lengths(k)));
        end
        report('');
        for name = fieldnames(params.simulation.filters)'
            if endsWith(name{1}, 'RLS')
                label = [name{1}, ' forgetting factor'];
            else
                label = [name{1}, ' step size'];
            end
            field(label, num2str(params.simulation.filters.(name{1})));
        end
        results = simulation(params.simulation.T, params.simulation.N, lengths, Pw.bpir, c, checkpoint, @report, params.simulation.filters);
        report_results(results);
        end_section();
    end

    % run optimize parameters
    if optpara_mode
        begin_section('Optimize Parameters');
        rng(params.general.matlab_seed, 'twister');
        field('Algorithm', params.optimization.alg);
        field('Iterations', count_text(params.optimization.T));
        field('Experiments', count_text(params.optimization.N));
        field('Filter lengths', mat2str(params.optimization.L_vec));
        combinations = numel(params.optimization.L_vec);
        if any(strcmpi(params.optimization.alg, {'LMS', 'NLMS', 'FxLMS', 'FxNLMS'}))
            field('Step sizes', mat2str(params.optimization.mu_vec));
            combinations = combinations*numel(params.optimization.mu_vec);
        elseif any(strcmpi(params.optimization.alg, {'RLS', 'FxRLS'}))
            field('Forgetting factors', mat2str(params.optimization.beta_vec));
            combinations = combinations*numel(params.optimization.beta_vec);
        end
        field('Parameter combinations', count_text(combinations));
        report('');
        [opt_L, opt_mu, opt_beta] = optpara(params.optimization.T, params.optimization.N, params.optimization.L_vec, params.optimization.mu_vec, Pw.bpir, ...
            params.optimization.alg, c, checkpoint, @report, params.optimization.beta_vec);
        report('');
        field('Optimal filter length', count_text(opt_L));
        if isfinite(opt_mu)
            field('Optimal step size', num2str(opt_mu));
        elseif isfinite(opt_beta)
            field('Optimal forgetting factor', num2str(opt_beta));
        end
        end_section();
    end

    % run record audio
    if rec_mode
        begin_section('Record Audio');
        field('Recording duration', sprintf('%g s', params.recording.d));
        field('Audio playback', num2str(params.recording.p));
        report('');
        if ns_mode
            assert(round(params.recording.d*c.fs) >= max([2; cell2mat(struct2cell(params.noise.lengths))]), ...
                'Recording duration is too short for the selected filter length.');
        end
        report('Recording audio...');
        src = recorder(params.recording.d, c, params.recording.p, checkpoint);
        field('Recorded samples', count_text(numel(src)));
        report('Recording saved.');
        report('');
        end_section();
    end

    % run noise reduction on noisy speech or recording
    if ns_mode
        begin_section('Noise Reduction');
        rng(params.general.matlab_seed, 'twister');
        if rec_mode
            sampleName = 'New recording';
            field('Speech sample', sampleName);
        else
            sampleName = params.noise.sample;
            field('Speech sample', sampleName);
        end
        field('Noise intensity', sprintf('%g%%', params.noise.intensity));
        methods = {'W', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'};
        lengths = cellfun(@(name) params.noise.lengths.(name), methods);
        for k = 1:numel(methods)
            field([methods{k}, ' filter length'], count_text(lengths(k)));
        end
        field('Audio playback', params.noise.play);
        for name = fieldnames(params.noise.filters)'
            if endsWith(name{1}, 'RLS')
                label = [name{1}, ' forgetting factor'];
            else
                label = [name{1}, ' step size'];
            end
            field(label, num2str(params.noise.filters.(name{1})));
        end
        metadata = struct('sample', sampleName, 'intensity', params.noise.intensity);
        results = noisyspeech(src, x.noise * (params.noise.intensity/100), lengths, Pw.bpir, c, params.noise.play, checkpoint, @report, params.noise.filters, metadata);
        report_results(results);
        end_section();
    end

    checkpoint();
    summary('Completed');
catch ME
    if log_file ~= -1
        try
            if strcmp(ME.identifier, 'ANC:Stopped')
                emit(ME.message);
                summary('Stopped');
            else
                emit(['Error: ', ME.message]);
                summary('Failed');
            end
        catch
            % preserve the original error if logging fails
        end
    end
    rethrow(ME);
end

    % begin a numbered section and start its timer
    function begin_section(name)
        active_section = name;
        section_timer = tic;
        report(sprintf('[%02d] %s', numel(section_names)+1, upper(name)));
        report(repmat('-', 1, 60));
    end

    % store the section duration
    function end_section()
        elapsed = toc(section_timer);
        section_names{end+1} = active_section;
        section_times(end+1) = elapsed;
        active_section = '';
        field('Duration', duration_text(elapsed));
        report('');
    end

    % report measured filter errors
    function report_results(results)
        report('');
        report(sprintf('%-24s%s', 'Method', 'MSE'));
        if ismember('MSE', results.Properties.VariableNames)
            errors = results.MSE;
        else
            errors = results.Error;
        end
        for i = 1:height(results)
            if isfinite(errors(i))
                report(sprintf('%-24s%.6e', results.Method{i}, errors(i)));
            else
                report(sprintf('%-24s%s', results.Method{i}, 'Unstable'));
            end
        end
        valid = find(isfinite(errors));
        report('');
        if isempty(valid)
            field('Best method', 'None (unstable)');
        else
            [~, best] = min(errors(valid));
            field('Best method', results.Method{valid(best)});
        end
    end

    % render completion or failure without a cancellation checkpoint
    function summary(status)
        if ~isempty(active_section)
            elapsed = toc(section_timer);
            section_names{end+1} = active_section;
            section_times(end+1) = elapsed;
            active_section = '';
            emit(sprintf('%-24s: %s', 'Duration', duration_text(elapsed)));
            emit('');
        end
        banner_line = repmat('=', 1, 60);
        emit(banner_line);
        emit(centered('EXECUTION SUMMARY'));
        emit(banner_line);
        for i = 1:numel(section_names)
            emit(sprintf('%-24s: %s', section_names{i}, duration_text(section_times(i))));
        end
        emit(repmat('-', 1, 60));
        emit(sprintf('%-24s: %s', 'Total execution time', duration_text(toc(run_timer))));
        emit(sprintf('%-24s: %s', 'Finished', char(datetime('now', 'TimeZone', c.time_zone, 'Format', 'dd-MMM-yyyy HH:mm:ss'))));
        emit(sprintf('%-24s: %s', 'Status', status));
        emit(banner_line);
    end

    function banner(title)
        report(repmat('=', 1, 60));
        report(centered(title));
        report(repmat('=', 1, 60));
    end

    function text = centered(title)
        text = [repmat(' ', 1, floor((60-numel(title))/2)), title];
    end

    function field(label, value)
        report(sprintf('%-24s: %s', label, value));
    end

    function text = count_text(value)
        text = regexprep(sprintf('%d', value), '(?<=\d)(?=(\d{3})+$)', ',');
    end

    function text = duration_text(seconds)
        seconds = floor(seconds);
        text = sprintf('%02d:%02d:%02d', floor(seconds/3600), ...
            mod(floor(seconds/60), 60), mod(seconds, 60));
    end

    % log and report the current execution stage
    function report(message)
        checkpoint();
        if startsWith(message, 'Saving ')
            emit('');
        end
        emit(message);
        checkpoint();
    end

    function emit(message)
        fprintf(log_file, '%s\n', message);
        progress(message);
    end
end
