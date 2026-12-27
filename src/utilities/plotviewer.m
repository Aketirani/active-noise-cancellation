function plotviewer(parent, files, iconPath, time_zone)
% Displays saved plots with previous and next navigation
%
% Inputs:
%   parent   : MATLAB UI panel
%   files    : cell array of plot file paths in display order
%   iconPath : directory containing GUI icons
%   time_zone: display time zone (optional)

if nargin < 4
    time_zone = 'Europe/Copenhagen';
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

    % show the requested plot, wrapping at either end
    function showImage(direction)
        figIndex = mod(figIndex-1+direction, numPlots)+1;
        counter.Text = sprintf('Plot %d of %d', figIndex, numPlots);
        try
            plotImage.ImageSource = imread(files{figIndex});
            info = dir(files{figIndex});
            counter.Text = sprintf('Plot %d of %d | File Updated: %s', figIndex, numPlots, filetimestamp(info, time_zone));
        catch
            plotImage.ImageSource = '';
            counter.Text = sprintf('Plot %d of %d - Unavailable', figIndex, numPlots);
        end
    end
end
