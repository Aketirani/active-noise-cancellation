function fig = windowstyle(title, dimensions)
% Creates a light GUI window that fits the current monitor
%
% Inputs:
%   title      : [char] window title
%   dimensions : [1x2] preferred window width and height in pixels
%
% Output:
%   fig        : MATLAB UI figure

% fit the window within the primary screen
screen = get(groot, 'ScreenSize');
position = [100 100];

% fit and position the window within the monitor
margin = [20 40];
dimensions = min(dimensions, screen(3:4)-2*margin);
position = max(screen(1:2)+margin, ...
    min(position, screen(1:2)+screen(3:4)-dimensions-margin));

% create window; caller displays it after creating components
fig = uifigure('Name', title, 'Position', [position, dimensions], ...
    'Color', [1 1 1], 'Resize', 'on', 'Visible', 'off');
theme(fig, 'light');
end
