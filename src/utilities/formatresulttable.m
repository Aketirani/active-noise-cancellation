function data = formatresulttable(data)
% Format numeric result columns for the GUI without changing CSV contents.
% Use cells of character vectors so the output is portable across releases.

names = data.Properties.VariableNames;
if ismember('MSE', names)
    errorColumns = {'MSE'};
    if ismember('Error', names)
        if isnumeric(data.Error)
            empty = all(isnan(data.Error));
        else
            messages = string(data.Error);
            empty = all(ismissing(messages) | strlength(strtrim(messages)) == 0);
        end
        if empty, data.Error = []; end
    end
else
    errorColumns = {'Error'}; % earlier result files used Error for MSE
end

for name = errorColumns
    key = name{1};
    if ismember(key, data.Properties.VariableNames) && isnumeric(data.(key))
        values = data.(key);
        formatted = cellstr(string(compose('%.4e', values)));
        formatted(~isfinite(values)) = {'Unstable'};
        data.(key) = formatted;
    end
end
for name = {'Step Size', 'Forgetting Factor'}
    key = name{1};
    if ismember(key, data.Properties.VariableNames) && isnumeric(data.(key))
        values = data.(key);
        formatted = cellstr(string(compose('%g', values)));
        formatted(~isfinite(values)) = {'—'};
        data.(key) = formatted;
    end
end
end
