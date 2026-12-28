% Main application
%
% Usage:
%   Execute the script to run simulations and evaluate the ANC algorithms
%   Adjust the parameters and modes according to specific requirements
%   Ensure the required data files are available before running the script

% initialize settings
clear, clc
addpath(genpath(fullfile(pwd, 'src')));

% run application
try
    app = gui;
catch ME
    % handle platforms without interactive UI windows
    stack = {ME.stack.name};
    message = lower(ME.message);
    unsupportedUI = any(contains(stack, 'uifigureImpl')) && ...
        (contains(lower(ME.identifier), 'capability') || ...
         contains(message, 'webwindow') || ...
         contains(message, {'not supported', 'unsupported', 'not available', 'unavailable'}));

    if ~unsupportedUI
        rethrow(ME);
    end

    fprintf('The ANC GUI is not supported on this MATLAB platform.\n');
    fprintf('Use MATLAB Desktop, MATLAB Online, or the Interactive Demo:\n');
    fprintf('https://aketirani.github.io/active-noise-cancellation/web/\n');
end
