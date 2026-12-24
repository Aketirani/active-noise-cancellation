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

log_file = -1;
try
    % read config
    if nargin < 8
        c = loadconfig();
    end

    % create output directories
    if ~isfolder(c.log_path), mkdir(c.log_path); end
    if sim_mode || optpara_mode || ns_mode
        if ~isfolder(c.res_path), mkdir(c.res_path); end
        if ~isfolder(c.plot_path), mkdir(c.plot_path); end
    end
    if rec_mode && ~isfolder(c.data_path), mkdir(c.data_path); end

    % open daily log file
    log_name = fullfile(c.log_path, [c.log1, char(datetime('now', 'Format', c.log2)), c.log3]);
    log_file = fopen(log_name, 'a');
    if log_file == -1
        error('Unable to open log file: %s', log_name);
    end
    log_cleanup = onCleanup(@() fclose(log_file));
    fprintf(log_file, 'Application Started On %s \n', char(datetime('now', 'Format', 'dd-MMM-yyyy HH:mm:ss')));

    % load data
    report('Loading Data...');
    if sim_mode || optpara_mode || ns_mode
        Pw = load(fullfile(c.data_path, c.data3));
    end
    if ns_mode
        x = load(fullfile(c.data_path, c.data2));
        if ~rec_mode
            s = load(fullfile(c.data_path, c.data1));
            src = s.speech;
        end
    end

    % initialize parameters
    report('Initializing Parameters...');
    if nargin < 7
        params = parameters();
    else
        params = parameters(params);
    end
    report(sprintf('Recording: d=%g s, p=%d', params.d, params.p));
    report(sprintf('Simulation and Noise Reduction: T=%d, N=%d, L=%d, play=%s', ...
        params.T, params.N, params.L, params.play));
    report(sprintf('Optimization: alg=%s, L_vec=%s, mu_vec=%s', ...
        params.alg, mat2str(params.L_vec), mat2str(params.mu_vec)));

    % run record audio
    if rec_mode == true
        if ns_mode
            assert(round(params.d*c.fs) >= max(2, params.L), ...
                'Recording duration is too short for the selected filter length.');
        end
        report('Running Record Audio...');
        src = recorder(params.d, c, params.p, checkpoint);
    end

    % run simulate adaptive filters
    if sim_mode == true
        report('Running Simulate Adaptive Filters...');
        simulation(params.T, params.N, params.L, Pw.bpir, c, checkpoint, @report);
    end

    % run optimize parameters
    if optpara_mode == true
        report('Running Optimize Parameters...');
        optpara(params.T, params.N, params.L_vec, params.mu_vec, Pw.bpir, ...
            params.alg, c, checkpoint, @report);
    end

    % run noise reduction on noisy speech or recording
    if ns_mode == true
        report('Running Noise Reduction On Noisy Speech...');
        noisyspeech(src, x.noise, params.L, Pw.bpir, c, params.play, checkpoint, @report);
    end

    checkpoint();

    % finish execution
    fprintf(log_file, 'Application Finished On %s \n', char(datetime('now', 'Format', 'dd-MMM-yyyy HH:mm:ss')));
catch ME
    if log_file ~= -1
        try
            if strcmp(ME.identifier, 'ANC:Stopped')
                fprintf(log_file, '%s\n', ME.message);
            else
                fprintf(log_file, 'Error: %s\n', ME.message);
            end
        catch
            % preserve the original error if logging fails
        end
    end
    rethrow(ME);
end

    % log and report the current execution stage
    function report(message)
        checkpoint();
        fprintf(log_file, '%s\n', message);
        progress(message);
        checkpoint();
    end
end
