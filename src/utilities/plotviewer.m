function plotviewer(parent, files, iconPath)
% Displays saved plots with previous and next navigation
%
% Inputs:
%   parent   : MATLAB UI figure or panel
%   files    : cell array of plot file paths in display order
%   iconPath : directory containing GUI icons (optional)

if nargin < 3
    c = loadconfig();
    iconPath = fullfile(c.image_path, 'icons');
end

% create viewer layout
layout = uigridlayout(parent, [3 1], 'RowHeight', {'1x', 24, 34}, ...
    'Padding', [15 15 15 15], 'BackgroundColor', [1 1 1]);
plotImage = uiimage(layout, 'ScaleMethod', 'fit');
counter = uilabel(layout, 'HorizontalAlignment', 'center', ...
    'FontColor', [0.25 0.30 0.35]);
nav = uigridlayout(layout, [1 2], 'Padding', [0 0 0 0], ...
    'ColumnWidth', {'1x', '1x'}, 'BackgroundColor', [1 1 1]);
previous = uibutton(nav, 'Text', 'Previous', 'Icon', fullfile(iconPath, 'previous.svg'), ...
    'ButtonPushedFcn', @(~, ~) showImage(-1));
next = uibutton(nav, 'Text', 'Next', 'Icon', fullfile(iconPath, 'next.svg'), ...
    'ButtonPushedFcn', @(~, ~) showImage(1));
if isa(parent, 'matlab.ui.Figure')
    nav.ColumnWidth = {'1x', '1x', '1x'};
    uibutton(nav, 'Text', 'Close', 'Icon', fullfile(iconPath, 'closewhite.svg'), ...
        'BackgroundColor', [0.20 0.36 0.50], 'FontColor', [1 1 1], 'ButtonPushedFcn', @(~, ~) close(parent));
end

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
parent.Visible = 'on';

    % show the requested plot, wrapping at either end
    function showImage(direction)
        figIndex = mod(figIndex-1+direction, numPlots)+1;
        counter.Text = sprintf('Plot %d of %d', figIndex, numPlots);
        try
            plotImage.ImageSource = imread(files{figIndex});
            info = dir(files{figIndex});
            counter.Text = sprintf('Plot %d of %d | File Updated: %s', figIndex, numPlots, info.date);
        catch
            plotImage.ImageSource = '';
            counter.Text = sprintf('Plot %d of %d - Unavailable', figIndex, numPlots);
        end
    end
end
