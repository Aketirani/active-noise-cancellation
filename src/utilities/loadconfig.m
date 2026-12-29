function p = loadconfig(file)
% Load configuration parameters from a text file.
%
% Inputs:
%   file : [char] path to the configuration text file (optional, defaults to repository config)
%
% Output:
%   p : [struct] containing the loaded configuration parameters

% resolve default configuration relative to the repository
if nargin == 0
    root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    file = fullfile(root, 'config', 'config.txt');
end
assert(ischar(file), 'File path must be a character vector.');

% open the configuration file
fid = fopen(file, 'r');
if fid == -1
    error('Config file not found or unable to open.');
end
file_cleanup = onCleanup(@() fclose(fid));

% read parameters from the config file
p = struct();
section = '';
while ~feof(fid)
    line = strtrim(fgetl(fid));
    if isempty(line) || startsWith(line, '%')
        continue
    end
    if startsWith(line, '[') && endsWith(line, ']')
        section = line(2:end-1);
        assert(isvarname(section) && ~isfield(p, section), 'Invalid or duplicate section: %s', section);
        p.(section) = struct();
        continue
    end
    separator = find(line == ':', 1);
    assert(~isempty(separator), 'Missing colon in configuration: %s', line)
    name = strtrim(line(1:separator-1));
    value = strtrim(line(separator+1:end));
    target = p;
    if ~isempty(section), target = p.(section); end
    assert(isvarname(name) && ~isfield(target,name), 'Invalid or duplicate configuration name: %s', name)
    assert(~isempty(value), 'Missing configuration value: %s', name)
    if value(1) == char(39) || value(1) == char(34)
        last = find(value(2:end) == value(1), 1)+1;
        assert(~isempty(last), 'Unclosed quote: %s', name)
        tail = strtrim(value(last+1:end));
        assert(isempty(tail) || startsWith(tail,'%'), 'Unexpected text: %s', name)
        value = value(2:last-1);
    else
        value = strtrim(regexprep(value, '%.*$', ''));
        assert(~isempty(value), 'Missing configuration value: %s', name)
        number = str2double(value);
        if ~isnan(number)
            value = number;
        elseif contains(value, ',')
            value = str2double(strtrim(strsplit(value, ',')));
            assert(all(isfinite(value)), 'Invalid numeric list: %s', name);
        end
    end
    if nargin == 0 && endsWith(name, '_path')
        assert(ischar(value), 'Invalid path: %s', name)
        if isempty(regexp(value, '^([/\\~]|[A-Za-z]:)', 'once'))
            value = fullfile(root, value);
        end
    end
    if isempty(section), p.(name) = value; else, p.(section).(name) = value; end
end
% Compatibility metadata derived from the parameter file, not duplicated.
if nargin == 0
    defaults = loadparameterconfig();
    p.fs = defaults.general.sample_rate;
    p.time_zone = defaults.general.time_zone;
end
