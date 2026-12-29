function p = loadconfig(file)
% Read the shared section-based configuration format.
% With no argument, map the file paths to the MATLAB execution API.

root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
defaultFile = nargin == 0;
if defaultFile
    file = fullfile(root, 'config', 'config.txt');
end
assert(ischar(file), 'File path must be a character vector.');

fid = fopen(file, 'r');
assert(fid ~= -1, 'Config file not found or unable to open: %s', file);
file_cleanup = onCleanup(@() fclose(fid));

p = struct();
section = '';
numeric = '^[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?$';
while ~feof(fid)
    raw = fgetl(fid);
    if ~ischar(raw), break; end
    line = strtrim(raw);
    if isempty(line) || startsWith(line, '#'), continue; end
    heading = regexp(line, '^\[([a-z][a-z0-9_]*)\]$', 'tokens', 'once');
    if ~isempty(heading)
        section = heading{1};
        assert(isvarname(section) && ~isfield(p, section), 'Invalid or duplicate section: %s', section);
        p.(section) = struct();
        continue
    end
    entry = regexp(line, '^([a-z][a-z0-9_]*)\s*=\s*(.+)$', 'tokens', 'once');
    assert(~isempty(section) && ~isempty(entry), 'Invalid configuration line: %s', line);
    name = entry{1};
    value = strtrim(entry{2});
    assert(isvarname(name) && ~isfield(p.(section), name), 'Invalid or duplicate configuration name: %s', name);
    assert(~isempty(value), 'Missing configuration value: %s', name);
    if value(1) == char(39) || value(1) == char(34)
        assert(numel(value) >= 2 && value(end) == value(1) && ...
            ~any(value(2:end-1) == value(1)), 'Invalid quoted value: %s', name);
        value = value(2:end-1);
    elseif ~isempty(regexp(value, numeric, 'once')) || contains(value, ',')
        parts = strtrim(strsplit(value, ',', 'CollapseDelimiters', false));
        assert(all(cellfun(@(v) ~isempty(regexp(v, numeric, 'once')), parts)), 'Invalid numeric value: %s', name);
        value = str2double(parts);
        assert(all(isfinite(value)), 'Invalid numeric value: %s', name);
    end
    p.(section).(name) = value;
end

if defaultFile
    % Preserve the existing MATLAB execution API while keeping the file readable.
    cfg = p;
    p = struct( ...
        'log_path', resolvepath(root, cfg.logs.path), ...
        'log1', cfg.logs.filename_prefix, 'log2', cfg.logs.date_format, 'log3', cfg.logs.file_extension, ...
        'res_path', resolvepath(root, cfg.results.path), ...
        'res1', cfg.results.simulation, 'res2', cfg.results.optimization, 'res3', cfg.results.noise_reduction, ...
        'plot_path', resolvepath(root, cfg.plots.path), ...
        'fig1', cfg.plots.simulation_performance, 'fig2', cfg.plots.simulation_convergence, ...
        'fig3', cfg.plots.optimization, 'fig4', cfg.plots.noise_performance, ...
        'fig5', cfg.plots.noise_convergence, 'fig6', cfg.plots.noise_comparison, ...
        'data_path', resolvepath(root, cfg.data.path), ...
        'data1', cfg.data.speech, 'data2', cfg.data.noise, 'data3', cfg.data.primary_path, ...
        'data4', cfg.data.recording, 'data5', cfg.data.example_recording, ...
        'image_path', resolvepath(root, cfg.images.path), 'image1', cfg.images.anc_diagram);
    defaults = loadparameterconfig();
    p.fs = defaults.general.sample_rate;
    p.time_zone = defaults.general.time_zone;
end
end

function path = resolvepath(root, path)
assert(ischar(path) && ~isempty(path), 'Invalid configuration path.');
if isempty(regexp(path, '^([/\\~]|[A-Za-z]:)', 'once'))
    path = fullfile(root, path);
end
end
