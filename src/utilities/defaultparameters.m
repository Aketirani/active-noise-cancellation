function p = defaultparameters()
% Map the shared text configuration to the MATLAB execution API.
cfg = loadparameterconfig();
methods = {'W', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'};
p.general = cfg.general;
for section = {'simulation', 'noise'}
    mode = section{1};
    source = mode;
    if strcmp(mode, 'noise'), source = 'noise_reduction'; end
    v = cfg.(source);
    for k = 1:numel(methods)
        name = methods{k}; label = lower(name);
        if strcmp(name, 'W'), label = 'wiener'; end
        p.(mode).lengths.(name) = v.([label '_filter_length']);
        if endsWith(name, 'LMS')
            p.(mode).filters.(name) = v.([label '_step_size']);
        elseif endsWith(name, 'RLS')
            p.(mode).filters.(name) = v.([label '_forgetting_factor']);
        end
    end
end
p.simulation.T = cfg.simulation.iterations;
p.simulation.N = cfg.simulation.experiments;
p.optimization.alg = cfg.optimization.algorithm;
if strcmp(p.optimization.alg, 'Wiener'), p.optimization.alg = 'W'; end
p.optimization.T = cfg.optimization.iterations;
p.optimization.N = cfg.optimization.experiments;
for k = 1:numel(methods)
    name = methods{k}; label = lower(name);
    if strcmp(name,'W'), label = 'wiener'; end
    grid = struct('L_vec', cfg.optimization.([label '_filter_lengths']), 'mu_vec', [], 'beta_vec', []);
    if endsWith(name, 'LMS'), grid.mu_vec = cfg.optimization.([label '_step_sizes']); end
    if endsWith(name, 'RLS'), grid.beta_vec = cfg.optimization.([label '_forgetting_factors']); end
    p.optimization.grids.(name) = grid;
end
% Legacy flat optimization API retains its independent active candidate fields.
p.optimization.L_vec = p.optimization.grids.(p.optimization.alg).L_vec;
p.optimization.mu_vec = p.optimization.grids.LMS.mu_vec;
p.optimization.beta_vec = p.optimization.grids.RLS.beta_vec;
active = p.optimization.grids.(p.optimization.alg);
if ~isempty(active.mu_vec), p.optimization.mu_vec = active.mu_vec; end
if ~isempty(active.beta_vec), p.optimization.beta_vec = active.beta_vec; end
p.noise.sample = cfg.noise_reduction.speech_sample;
p.noise.intensity = cfg.noise_reduction.noise_intensity;
p.noise.play = cfg.noise_reduction.audio_playback;
p.recording = struct('d', cfg.general.recording_duration, 'p', cfg.general.play_recording);
end
