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
while ~feof(fid)
    line = fgetl(fid);
    if isempty(strtrim(line)) || startsWith(strtrim(line), '%')
        continue;
    end
    commentIdx = strfind(line, '%');
    if ~isempty(commentIdx)
        line = line(1:commentIdx(1)-1);
    end
    separator = find(line == ':', 1);
    paramName = strtrim(line(1:separator-1));
    paramValue = strtrim(line(separator+1:end));
    if startsWith(paramValue, '''') && endsWith(paramValue, '''')
        paramValue = paramValue(2:end-1);
    end
    if startsWith(paramValue, '"') && endsWith(paramValue, '"')
        paramValue = paramValue(2:end-1);
    end
    if nargin == 0 && endsWith(paramName, '_path')
        if isempty(regexp(paramValue, '^([/\\~]|[A-Za-z]:)', 'once'))
            paramValue = fullfile(root, paramValue);
        end
        p.(paramName) = paramValue;
    elseif strcmpi(paramValue, 'true') || strcmpi(paramValue, 'false')
        p.(paramName) = strcmpi(paramValue, 'true');
    elseif contains(paramValue, '[') && contains(paramValue, ']')
        p.(paramName) = str2num(paramValue);
    elseif isempty(str2num(paramValue))
        p.(paramName) = paramValue;
    else
        p.(paramName) = str2double(paramValue);
    end
end
