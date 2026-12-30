function [data, bestRows] = resulttable(raw, direction, column)
% Sorts and formats results for display in the MATLAB GUI.
%
% Inputs:
%   raw       : [table] original experiment results including MSE
%   direction : [char] optional sort direction ('default', 'ascend', 'descend')
%   column    : [char] optional sort column (default: 'MSE')
%
% Outputs:
%   data     : [table] sorted results with formatted numeric and missing values
%   bestRows : [Kx1] row indices of optimal candidates in the displayed table
%
% Missing or unstable results are placed last when sorting.

if nargin < 2, direction = 'default'; end
if nargin < 3 || isempty(column), column = 'MSE'; end
% readtable can infer entirely missing numeric columns as text.
for name = {'MSE', 'Step Size', 'Forgetting Factor'}
    key = name{1};
    if ismember(key, raw.Properties.VariableNames) && ~isnumeric(raw.(key))
        raw.(key) = str2double(string(raw.(key)));
    end
end
indices = (1:height(raw))';
if ~strcmp(direction, 'default')
    key = raw.(column);
    if isnumeric(key) || islogical(key)
        valid = isfinite(key);
    else
        key = lower(strtrim(string(key)));
        valid = ~ismissing(key) & strlength(key) > 0;
    end
    valid = valid & isfinite(raw.MSE);
    stable = indices(valid);
    [~, permutation] = sort(key(valid), direction);
    indices = [stable(permutation); indices(~valid)];
end
bestRows = [];
if ismember('Best', raw.Properties.VariableNames)
    flags = ismember(lower(strtrim(string(raw.Best))), ["1", "true"]);
    bestRows = find(flags(indices) & isfinite(raw.MSE(indices)));
end
data = raw(indices,:);
if ismember('Error', data.Properties.VariableNames)
    messages = string(data.Error);
    if all(ismissing(messages) | strlength(strtrim(messages)) == 0) || ...
            (isnumeric(data.Error) && all(isnan(data.Error)))
        data.Error = [];
    end
end
for key = {'MSE', 'Step Size', 'Forgetting Factor'}
    name = key{1};
    if ~ismember(name, data.Properties.VariableNames), continue; end
    values = data.(name);
    format = '%g'; missing = '—';
    if strcmp(name, 'MSE'), format = '%.4e'; missing = 'Unstable'; end
    formatted = cellstr(string(compose(format, values)));
    formatted(~isfinite(values)) = {missing};
    data.(name) = formatted;
end
end
