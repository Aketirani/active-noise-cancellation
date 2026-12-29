function [data, bestRows, canOrder] = resulttableview(raw, direction, column)
% Prepare a display-only result view; preserve numeric MSE for ordering.
if nargin < 2, direction = 'default'; end
validatestring(direction, {'default', 'ascend', 'descend'});
names = raw.Properties.VariableNames;
if nargin < 3 || isempty(column)
    if ismember('MSE', names), column = 'MSE'; else, column = 'Error'; end
end
values = [];
canOrder = false;
if ismember('MSE', names) && isnumeric(raw.MSE)
    values = raw.MSE;
    canOrder = true;
elseif ismember('Error', names) && isnumeric(raw.Error)
    % Compatibility with earlier CSV files using Error for MSE.
    values = raw.Error;
    canOrder = true;
end

indices = (1:height(raw)).';
if ismember(column, names) && ~strcmp(direction, 'default')
    key = raw.(column);
    if isnumeric(key) || islogical(key)
        valid = isfinite(key);
    else
        key = lower(strtrim(string(key)));
        valid = ~ismissing(key) & strlength(key) > 0;
    end
    if canOrder, valid = valid & isfinite(values); end
    stable = indices(valid);
    % MATLAB sort preserves the relative order of equal keys.
    [~, permutation] = sort(key(valid), direction);
    indices = [stable(permutation); indices(~valid)];
end

bestRows = [];
if ismember('Best', names)
    flags = raw.Best;
    if isnumeric(flags) || islogical(flags)
        marked = flags == 1;
    else
        marked = ismember(lower(strtrim(string(flags))), ["1", "true"]);
    end
    if canOrder, marked = marked & isfinite(values); end
    bestRows = find(marked(indices));
end
data = formatresulttable(raw(indices, :));
end
