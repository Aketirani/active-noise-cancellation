function plotlegend(ax)
% Applies the algorithm colors and creates a single-row legend

labels = {'W', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'};
colors = [0 0 0; 0 0 1; 230 25 25; 21 159 39; ...
    0 169 192; 208 0 208; 212 173 0];
colors(3:end,:) = colors(3:end,:)/255;

% Match colors to the lines in their plotting order
lines = flipud(findobj(ax, 'Type', 'line'));
for i = 1:length(labels)
    lines(i).Color = colors(i,:);
end

% Reserve space below the plot for an evenly spaced legend
fig = ancestor(ax, 'figure');
set(ax, 'Units', 'normalized', 'Position', [0.13, 0.22, 0.775, 0.71]);
legend_ax = axes('Parent', fig, 'Units', 'normalized', ...
    'Position', [0.13, 0.07, 0.775, 0.06], ...
    'XLim', [0, length(labels)], 'YLim', [0, 1], ...
    'Visible', 'off', 'Color', 'none');

for i = 1:length(labels)
    x = i-1;
    line(legend_ax, [x+0.04, x+0.24], [0.5, 0.5], ...
        'Color', colors(i,:), 'LineWidth', 1.25);
    text(legend_ax, x+0.31, 0.5, labels{i}, 'FontSize', 11, ...
        'Color', [0.2, 0.2, 0.2], 'VerticalAlignment', 'middle');
end
axes(ax);
end
