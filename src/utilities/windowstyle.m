function fig = windowstyle(title, dimensions, position)
% Creates a light GUI window that fits the current monitor
%
% Inputs:
%   title      : [char] window title
%   dimensions : [1x2] preferred window width and height in pixels
%   position   : [1x2] preferred lower-left position (optional)
%
% Output:
%   fig        : MATLAB UI figure

if nargin < 3
    position = [100 100];
end

% find the monitor containing the preferred position
monitors = get(groot, 'MonitorPositions');
idx = find(all(position >= monitors(:,1:2), 2) & ...
    all(position < monitors(:,1:2)+monitors(:,3:4), 2), 1);
if isempty(idx)
    idx = 1;
end
screen = monitors(idx,:);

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
