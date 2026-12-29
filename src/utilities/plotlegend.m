function plotlegend(ax, labels)
% Creates a single-row legend, applying algorithm colors by default

% match lines to their plotting order
lines = flipud(findobj(ax, 'Type', 'line'));
if nargin < 2
    labels = {'Wiener', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'};
    colors = [0 0 0; 0 0 255; 230 25 25; 21 159 39; ...
        0 169 192; 208 0 208; 212 173 0]/255;
    for i = 1:length(labels)
        lines(i).Color = colors(i,:);
    end
end

% use a wrapped native legend for unusually large custom grids
if numel(labels) > 7 || any(strlength(string(labels)) > 9)
    legend(ax, lines, labels, 'Location', 'southoutside', 'NumColumns', min(5,numel(labels)));
    return
end

% reserve space below the plot for an evenly spaced legend
fig = ancestor(ax, 'figure');
set(ax, 'Units', 'normalized', 'Position', [0.13, 0.22, 0.775, 0.71]);
legend_ax = axes('Parent', fig, 'Units', 'normalized', ...
    'Position', [0.13, 0.07, 0.775, 0.06], ...
    'XLim', [0, length(labels)], 'YLim', [0, 1], ...
    'Visible', 'off', 'Color', 'none');

for i = 1:length(labels)
    x = i-1;
    line(legend_ax, [x+0.04, x+0.24], [0.5, 0.5], ...
        'Color', lines(i).Color, 'LineWidth', lines(i).LineWidth, ...
        'LineStyle', lines(i).LineStyle);
    if ~strcmp(lines(i).Marker, 'none')
        line(legend_ax, x+0.14, 0.5, 'Color', lines(i).Color, ...
            'Marker', lines(i).Marker, 'MarkerSize', lines(i).MarkerSize, ...
            'LineWidth', lines(i).LineWidth, 'LineStyle', 'none');
    end
    text(legend_ax, x+0.31, 0.5, labels{i}, 'FontSize', 11, ...
        'Color', [0.2, 0.2, 0.2], 'VerticalAlignment', 'middle');
end
end

