function plotviewer(window, files)
% Displays saved plots with previous and next navigation
%
% Inputs:
%   window : MATLAB UI figure
%   files  : cell array of plot file paths in display order

% create viewer layout
layout = uigridlayout(window, [3 1], 'RowHeight', {'1x', 24, 34}, ...
    'Padding', [15 15 15 15], 'BackgroundColor', [1 1 1]);
plotImage = uiimage(layout, 'ScaleMethod', 'fit');
counter = uilabel(layout, 'HorizontalAlignment', 'center', ...
    'FontColor', [0.25 0.30 0.35]);
nav = uigridlayout(layout, [1 3], 'Padding', [0 0 0 0], ...
    'ColumnWidth', {'1x', '1x', '1x'}, 'BackgroundColor', [1 1 1]);
previous = uibutton(nav, 'Text', 'Previous', 'ButtonPushedFcn', @(~, ~) showImage(-1));
next = uibutton(nav, 'Text', 'Next', 'ButtonPushedFcn', @(~, ~) showImage(1));
uibutton(nav, 'Text', 'Close', 'BackgroundColor', [0.93 0.94 0.95], ...
    'ButtonPushedFcn', @(~, ~) close(window));

set([previous, next], 'BackgroundColor', [0.93 0.94 0.95]);

% initialize plot navigation
figIndex = 1;
numPlots = numel(files);
if numPlots == 0
    counter.Text = 'No plots configured';
    set([previous, next], 'Enable', 'off');
else
    showImage(0);
end
window.Visible = 'on';

    % show the requested plot, wrapping at either end
    function showImage(direction)
        figIndex = mod(figIndex-1+direction, numPlots)+1;
        counter.Text = sprintf('%d/%d', figIndex, numPlots);
        try
            plotImage.ImageSource = imread(files{figIndex});
        catch
            plotImage.ImageSource = '';
            counter.Text = sprintf('%d/%d - Plot unavailable', figIndex, numPlots);
        end
    end
end
