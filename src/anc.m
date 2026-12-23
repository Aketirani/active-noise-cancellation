function anc(rec_mode, sim_mode, optpara_mode, ns_mode, progress)
% Active noise cancellation using filtered adaptive algorithms
%
% Inputs:
%   rec_mode     : [boolean] indicating whether to record audio
%   sim_mode     : [boolean] indicating whether to simulate filters
%   optpara_mode : [boolean] indicating whether to optimize parameters
%   ns_mode      : [boolean] indicating whether to perform noise reduction on noisy speech
%   progress     : [function handle] optional callback for status messages

if nargin < 5
    progress = @(~) [];
end

log_file = -1;
try
    % read config
    c = loadconfig();

    % create log file
    log_name = fullfile(c.log_path, [c.log1, datestr(datetime('now'), c.log2), c.log3]);
    log_file = fopen(log_name, 'w');
    if log_file == -1
        error('Unable to open log file: %s', log_name);
    end
    log_cleanup = onCleanup(@() fclose(log_file));
    fprintf(log_file, 'Application Started On %s \n', datestr(datetime('now')));

    % load data
    report('Loading Data...');
    s = load(fullfile(c.data_path, c.data1));  % speech
    x = load(fullfile(c.data_path, c.data2));  % noise
    Pw = load(fullfile(c.data_path, c.data3)); % filter

    % initialize parameters
    report('Initializing Parameters...');
    d = 4;                                     % recording duration
    p = 0;                                     % play recorded audio
    T = 2000;                                  % number of iterations
    N = 200;                                   % number of experiments
    L = 10;                                    % filter length
    L_vec = [10, 12, 14, 16];                  % filter length vector
    mu_vec = [0.01, 0.03, 0.05, 0.07, 0.09];   % step size vector
    alg = 'LMS';                               % algorithm type
    play = 'none';                             % audio to play
    src = s.speech;                            % default speech signal

    % run record audio
    if rec_mode == true
        report('Running Record Audio...');
        src = recorder(d, c, p);
    end

    % run simulate adaptive filters
    if sim_mode == true
        report('Running Simulate Adaptive Filters...');
        simulation(T, N, L, Pw.bpir, c);
    end

    % run optimize parameters
    if optpara_mode == true
        report('Running Optimize Parameters...');
        optpara(T, N, L_vec, mu_vec, Pw.bpir, alg, c);
    end

    % run noise reduction on noisy speech or recording
    if ns_mode == true
        report('Running Noise Reduction On Noisy Speech...');
        noisyspeech(src, x.noise, L, Pw.bpir, c, play);
    end

    % close log file
    fprintf(log_file, 'Application Finished On %s \n', datestr(datetime('now')));
catch ME
    if log_file ~= -1
        try
            fprintf(log_file, 'Error: %s\n', ME.message);
        catch
            % preserve the original error if logging fails
        end
    end
    rethrow(ME);
end

    % log and report the current execution stage
    function report(message)
        fprintf(log_file, '%s\n', message);
        progress(message);
    end
end
