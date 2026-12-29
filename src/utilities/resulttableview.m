function [data, bestRows, canOrder] = resulttableview(raw, direction)
% Prepare a display-only result view; preserve numeric MSE for ordering.
if nargin < 2, direction = 'default'; end
validatestring(direction, {'default', 'ascend', 'descend'});
names = raw.Properties.VariableNames;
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
if canOrder && ~strcmp(direction, 'default')
    valid = isfinite(values);
    stable = indices(valid);
    score = values(valid);
    if strcmp(direction, 'descend'), score = -score; end
    % Use original row index as a tie-breaker; unstable rows always last.
    [~, permutation] = sortrows([score(:), stable], [1 2]);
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
