function config = loadconfig(filename)
% Reads a configuration file into a structure of named sections.
%
% Inputs:
%   filename : [char] filename in config/ (config.txt or parameters.txt)
%
% Outputs:
%   config : [struct] named sections containing parsed configuration values
%
% Supports text, numbers and comma-separated numeric lists. File paths in
% config.txt are resolved relative to the repository root.

root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
lines = readlines(fullfile(root, 'config', filename));
config = struct();
section = '';
for raw = lines'
    line = char(strtrim(raw));
    if isempty(line) || startsWith(line, '#'), continue; end
    if startsWith(line, '[') && endsWith(line, ']')
        section = line(2:end-1);
        assert(isvarname(section) && ~isfield(config, section), 'Invalid or duplicate section: %s', section);
        config.(section) = struct();
        continue
    end
    entry = regexp(line, '^([a-z][a-z0-9_]*)\s*=\s*(.+)$', 'tokens', 'once');
    assert(~isempty(section) && ~isempty(entry), 'Invalid configuration line: %s', line);
    name = entry{1};
    value = strtrim(entry{2});
    assert(~isfield(config.(section), name), 'Duplicate configuration key: %s', name);
    if (startsWith(value, "'") && endsWith(value, "'")) || ...
            (startsWith(value, '"') && endsWith(value, '"'))
        value = value(2:end-1);
    else
        numbers = str2double(strsplit(value, ',', 'CollapseDelimiters', false));
        if all(isfinite(numbers)) && isreal(numbers)
            value = numbers;
        elseif contains(value, ',') || startsWith(value, "'") || startsWith(value, '"')
            error('Invalid configuration value: %s', line);
        end
    end
    config.(section).(name) = value;
end

% File locations are relative to the repository, not the current directory.
if strcmp(filename, 'config.txt')
    for section = fieldnames(config)'
        name = section{1};
        path = config.(name).path;
        if isempty(regexp(path, '^([/\\~]|[A-Za-z]:)', 'once'))
            config.(name).path = fullfile(root, path);
        end
    end
end
end
