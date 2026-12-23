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
while ~feof(fid)
    line = strtrim(fgetl(fid));
    if isempty(line) || startsWith(line, '%')
        continue
    end
    separator = find(line == ':', 1);
    assert(~isempty(separator), 'Missing colon in configuration: %s', line)
    name = strtrim(line(1:separator-1));
    value = strtrim(line(separator+1:end));
    assert(isvarname(name) && ~isfield(p,name), 'Invalid or duplicate configuration name: %s', name)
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
        if any(strcmpi(value, {'true', 'false'}))
            value = strcmpi(value, 'true');
        elseif startsWith(value,'[')
            assert(endsWith(value,']'), 'Unclosed numeric array: %s', name)
            rows = strsplit(value(2:end-1), ';');
            numbers = cellfun(@(row) str2double(regexp(strtrim(row), '[,\s]+', 'split')), rows, 'UniformOutput', false);
            value = vertcat(numbers{:});
            assert(isreal(value) && all(isfinite(value(:))), 'Invalid numeric array: %s', name)
        else
            number = str2double(value);
            if ~isnan(number)
                value = number;
            end
        end
    end
    if nargin == 0 && endsWith(name, '_path')
        assert(ischar(value), 'Invalid path: %s', name)
        if isempty(regexp(value, '^([/\\~]|[A-Za-z]:)', 'once'))
            value = fullfile(root, value);
        end
    end
    p.(name) = value;
end
