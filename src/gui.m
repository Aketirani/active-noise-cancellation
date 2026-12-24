classdef gui < matlab.apps.AppBase
% Graphical User Interface
%
% Properties:
%   - UIFigure          : main figure window
%   - ModeCheckBoxes    : checkboxes for the four execution modes
%   - RunAppButton      : button for running the application
%   - StopAppButton     : button for stopping the application
%   - CloseAppButton    : button for closing the application
%   - ClearLogButton    : button for clearing the displayed log
%   - NavigationButtons : navigation buttons for secondary windows
%   - StatusLabel       : current execution state
%   - ElapsedLabel      : elapsed run time
%   - StageLabel        : selected stage progress
%   - ProgressBar       : completed stage indicator
%   - AudioAvailable    : indicates whether recording is available
%   - RunStarted        : elapsed time reference
%   - LastUpdate        : most recent GUI refresh time
%   - StageCount        : number of selected stages
%   - StageIndex        : current stage number
%   - Config            : configuration struct
%   - OutputTextArea    : area for displaying logs and output
%   - Windows           : secondary figure windows
%   - Running           : indicates whether the application is running
%   - StopRequested     : indicates whether execution should stop

    properties (Access = private)
        UIFigure          matlab.ui.Figure
        ModeCheckBoxes    matlab.ui.control.CheckBox
        RunAppButton      matlab.ui.control.Button
        StopAppButton     matlab.ui.control.Button
        CloseAppButton    matlab.ui.control.Button
        ClearLogButton    matlab.ui.control.Button
        NavigationButtons matlab.ui.control.Button
        StatusLabel       matlab.ui.control.Label
        ElapsedLabel      matlab.ui.control.Label
        StageLabel        matlab.ui.control.Label
        ProgressBar       matlab.ui.container.GridLayout
        AudioAvailable    logical = true
        RunStarted        uint64 = uint64(0)
        LastUpdate        double = -Inf
        StageCount        double = 0
        StageIndex        double = 0
        Config            struct
        OutputTextArea    matlab.ui.control.TextArea
        Windows           matlab.ui.Figure
        Running           logical = false
        StopRequested     logical = false
    end

    methods (Access = private)
        % create a secondary window relative to the main window
        function window = createWindow(app, title, dimensions)
            pos = app.UIFigure.Position;
            window = windowstyle(title, dimensions, pos(1:2)+[10 40]);
            app.Windows = app.Windows(isvalid(app.Windows));
            app.Windows(end+1) = window;
        end

        % create an information window
        function showInfo(app, title, content)
            window = app.createWindow(title, [430 280]);
            layout = uigridlayout(window, [2 1], 'RowHeight', {'1x', 32}, ...
                'Padding', [15 15 15 15], 'BackgroundColor', [1 1 1]);
            uitextarea(layout, 'Value', content, 'Editable', false);
            uibutton(layout, 'Text', 'Close', 'BackgroundColor', [0.93 0.94 0.95], ...
                'ButtonPushedFcn', @(~, ~) close(window));
            window.Visible = 'on';
        end

        % show data descriptions
        function showDataDescriptions(app)
            content = {'Filter: Primary path impulse response.', ...
                'Noise: Reference noise used to evaluate noise reduction.', ...
                'Recording: Audio captured from the microphone.', ...
                'Speech: Clean speech used for noisy speech processing.'};
            app.showInfo('Data', content);
        end

        % show about information
        function showAbout(app)
            content = {'Active Noise Cancellation', '', 'Author:', ...
                'Aria Forsing Ketirani', '', 'Description:', ...
                'This project explores the applications of ANC methodology through implementation in MATLAB.', '', '© 2024'};
            app.showInfo('About', content);
        end

        % display configured plots in numerical order
        function showVisuals(app)
            if app.Running
                return
            end
            names = fieldnames(app.Config);
            names = names(~cellfun('isempty', regexp(names, '^fig[0-9]+$', 'once')));
            [~, order] = sort(str2double(erase(names, 'fig')));
            files = cellfun(@(name) fullfile(app.Config.plot_path, app.Config.(name)), ...
                names(order), 'UniformOutput', false);
            window = app.createWindow('Plots', [850 650]);
            plotviewer(window, files);
        end

        % display the configured result files
        function showResults(app)
            if app.Running
                return
            end
            window = app.createWindow('Results', [750 500]);
            layout = uigridlayout(window, [2 1], 'RowHeight', {'1x', 34}, ...
                'Padding', [15 15 15 15], 'BackgroundColor', [1 1 1]);
            tabs = uitabgroup(layout);
            names = {'Simulation', 'Optimal Parameters', 'Noisy Speech'};
            for i = 1:numel(names)
                tab = uitab(tabs, 'Title', names{i}, 'BackgroundColor', [1 1 1]);
                content = uigridlayout(tab, [1 1], 'BackgroundColor', [1 1 1]);
                file = fullfile(app.Config.res_path, app.Config.(sprintf('res%d', i)));
                if ~isfile(file)
                    uilabel(content, 'Text', 'No results available.', 'HorizontalAlignment', 'center');
                    continue
                end
                try
                    uitable(content, 'Data', readtable(file, 'VariableNamingRule', 'preserve'), 'ColumnWidth', 'auto');
                catch ME
                    uilabel(content, 'Text', ['Unable to read results: ', ME.message], 'WordWrap', 'on');
                end
            end
            uibutton(layout, 'Text', 'Close', 'BackgroundColor', [0.93 0.94 0.95], ...
                'ButtonPushedFcn', @(~, ~) close(window));
            window.Visible = 'on';
        end

        % clear the displayed log
        function clearLog(app)
            app.OutputTextArea.Value = {''};
        end

        % run application based on selected modes
        function runApplication(app)
            if app.Running
                return
            end
            modes = [app.ModeCheckBoxes.Value];
            if ~any(modes)
                app.OutputTextArea.Value = {'Select at least one mode.'};
                return
            end

            app.OutputTextArea.Value = {'Running application...'};
            app.StopRequested = false;
            app.StageCount = nnz(modes);
            app.StageIndex = 0;
            app.setProgress(0);
            app.StageLabel.Text = sprintf('0/%d Stages Completed', app.StageCount);
            app.StatusLabel.Text = 'Running';
            app.StatusLabel.FontColor = [0.20 0.36 0.50];
            app.RunStarted = tic;
            app.LastUpdate = -Inf;
            app.ElapsedLabel.Text = 'Elapsed: 00:00:00';
            app.setRunning(true);
            runCleanup = onCleanup(@() app.setRunning(false));
            try
                anc(modes(1), modes(2), modes(3), modes(4), ...
                    @(message) app.reportProgress(message), @() app.checkStop());
                app.StopAppButton.Enable = 'off';
                app.setProgress(app.StageCount);
                app.StageLabel.Text = sprintf('%d/%d Stages Completed', app.StageCount, app.StageCount);
                app.StatusLabel.Text = 'Completed';
                app.StatusLabel.FontColor = [0.16 0.45 0.27];
                app.logMessage('Application completed successfully.');
            catch ME
                app.StopAppButton.Enable = 'off';
                if strcmp(ME.identifier, 'ANC:Stopped')
                    app.StatusLabel.Text = 'Stopped';
                    app.StatusLabel.FontColor = [0.55 0.32 0.12];
                    app.logMessage(ME.message);
                else
                    app.StatusLabel.Text = 'Failed';
                    app.StatusLabel.FontColor = [0.65 0.20 0.18];
                    app.logMessage(['Error: ', ME.message]);
                end
            end
        end

        % disable controls while the application is running
        function setRunning(app, running)
            app.Running = running;
            state = 'on';
            app.StopAppButton.Enable = 'off';
            if running
                state = 'off';
                app.StopAppButton.Enable = 'on';
            end
            set(app.ModeCheckBoxes, 'Enable', state);
            if ~app.AudioAvailable
                app.ModeCheckBoxes(1).Enable = 'off';
            end
            set([app.RunAppButton, app.CloseAppButton, app.ClearLogButton, app.NavigationButtons], ...
                'Enable', state);
        end

        % request cancellation at the next safe point
        function stopApplication(app)
            if app.Running && ~app.StopRequested && app.StopAppButton.Enable
                app.StopRequested = true;
                app.StopAppButton.Enable = 'off';
                app.StatusLabel.Text = 'Stopping';
                app.logMessage('Stopping application...');
            end
        end

        % process pending callbacks and stop if requested
        function checkStop(app)
            elapsed = toc(app.RunStarted);
            if elapsed - app.LastUpdate >= 0.1
                app.LastUpdate = elapsed;
                app.updateElapsed();
                drawnow
            end
            if app.StopRequested
                error('ANC:Stopped', 'Application stopped by user.');
            end
        end

        % report stage progress using the existing pipeline messages
        function reportProgress(app, message)
            if startsWith(message, 'Running ')
                app.StageIndex = app.StageIndex + 1;
                completed = app.StageIndex - 1;
                app.setProgress(completed);
                app.StageLabel.Text = sprintf('%d/%d Stages Completed', completed, app.StageCount);
                app.StatusLabel.Text = ['Running: ', erase(message(9:end), '...')];
            end
            app.logMessage(message);
        end

        % display completed stages as a proportional progress bar
        function setProgress(app, completed)
            if completed == 0
                app.ProgressBar.ColumnWidth = {1, '1x'};
            elseif completed == app.StageCount
                app.ProgressBar.ColumnWidth = {'1x', 1};
            else
                app.ProgressBar.ColumnWidth = {sprintf('%dx', completed), ...
                    sprintf('%dx', app.StageCount-completed)};
            end
        end

        % update elapsed time at execution checkpoints
        function updateElapsed(app)
            elapsed = floor(toc(app.RunStarted));
            value = sprintf('Elapsed: %02d:%02d:%02d', floor(elapsed/3600), ...
                mod(floor(elapsed/60), 60), mod(elapsed, 60));
            if ~strcmp(app.ElapsedLabel.Text, value)
                app.ElapsedLabel.Text = value;
            end
        end

        % close the application when it is idle
        function closeApplication(app)
            if ~app.Running
                delete(app);
            end
        end

        % append execution messages
        function logMessage(app, message)
            app.OutputTextArea.Value = [app.OutputTextArea.Value(:); {message}];
            if app.Running
                app.updateElapsed();
            end
            scroll(app.OutputTextArea, 'bottom');
            drawnow
        end

        % create all UI components
        function createComponents(app)
            app.UIFigure = windowstyle('ANC GUI', [700 650]);
            app.UIFigure.CloseRequestFcn = @(~, ~) app.closeApplication();
            app.Config = loadconfig();
            iconPath = fullfile(app.Config.image_path, 'icons');

            layout = uigridlayout(app.UIFigure, [10 1], ...
                'RowHeight', {48, 150, 24, 22, 82, 30, '1x', 26, 22, 34}, ...
                'Padding', [16 16 16 16], 'RowSpacing', 8, 'BackgroundColor', [1 1 1], ...
                'Scrollable', 'on');

            if app.UIFigure.Position(4) < 630
                layout.RowHeight{7} = 100;
            end

            % navigation for secondary windows
            navigation = uigridlayout(layout, [1 4], 'Padding', [0 0 0 0], ...
                'ColumnWidth', {'1x', '1x', '1x', '1x'}, 'BackgroundColor', [1 1 1]);
            names = {'Data', 'Results', 'Plots', 'About'};
            menuIcons = {'data.svg', 'results.svg', 'plots.svg', 'about.svg'};
            callbacks = {@(~, ~) app.showDataDescriptions(), @(~, ~) app.showResults(), ...
                @(~, ~) app.showVisuals(), @(~, ~) app.showAbout()};
            for i = 1:numel(names)
                app.NavigationButtons(i) = uibutton(navigation, 'Text', names{i}, ...
                    'Icon', fullfile(iconPath, menuIcons{i}), 'IconAlignment', 'top', ...
                    'BackgroundColor', [0.96 0.97 0.98], 'FontColor', [0.20 0.36 0.50], ...
                    'ButtonPushedFcn', callbacks{i});
            end

            % display header image and information
            header = uiimage(layout, 'ScaleMethod', 'fit');
            try
                header.ImageSource = fullfile(app.Config.image_path, app.Config.image1);
            catch
                warning('Failed to load ANC header image.');
            end
            uilabel(layout, 'Text', 'Evaluate active noise cancellation algorithms using simulations and noisy speech.', ...
                'WordWrap', 'off', 'HorizontalAlignment', 'center', 'FontColor', [0.25 0.30 0.35]);

            % execution modes in pipeline order
            uilabel(layout, 'Text', 'Execution Modes', 'FontWeight', 'bold', 'FontSize', 14);
            modes = uigridlayout(layout, [2 2], 'RowHeight', {'1x', '1x'}, ...
                'ColumnWidth', {'1x', '1x'}, 'Padding', [0 0 0 0], ...
                'BackgroundColor', [1 1 1]);
            labels = {'Record Audio', 'Simulate Filters', 'Optimize Parameters', 'Noise Reduction'};
            icons = {'record.svg', 'simulation.svg', 'optimization.svg', 'reduction.svg'};
            tips = {'Record audio from a microphone.', ...
                'Compare adaptive filter performance on simulated signals.', ...
                'Find optimal filter parameters.', ...
                'Reduce noise using the default speech or a recording from the same run.'};
            for i = 1:numel(labels)
                panel = uipanel(modes, 'BackgroundColor', [0.96 0.97 0.98], 'BorderType', 'line');
                panel.Layout.Row = ceil(i/2);
                panel.Layout.Column = mod(i-1, 2)+1;
                item = uigridlayout(panel, [1 3], 'Padding', [10 0 10 0], ...
                    'ColumnWidth', {20, '1x', 18}, 'ColumnSpacing', 8, ...
                    'BackgroundColor', [0.96 0.97 0.98]);
                uiimage(item, 'ImageSource', fullfile(iconPath, icons{i}), ...
                    'ScaleMethod', 'fit', 'BackgroundColor', [0.96 0.97 0.98], 'Tooltip', tips{i});
                label = uilabel(item, 'Text', labels{i}, 'Tooltip', tips{i});
                app.ModeCheckBoxes(i) = uicheckbox(item, 'Text', '', 'Tooltip', tips{i});
                if i == 1
                    recordLabel = label;
                end
            end

            % recording is optional when no input device is detected
            try
                app.AudioAvailable = audiodevinfo(1) > 0;
                if ~app.AudioAvailable
                    app.ModeCheckBoxes(1).Enable = 'off';
                    app.ModeCheckBoxes(1).Tooltip = 'No audio input device detected. Reopen the GUI after connecting a microphone.';
                    recordLabel.Tooltip = app.ModeCheckBoxes(1).Tooltip;
                    recordLabel.Enable = 'off';
                end
            catch
                % allow recording if device detection itself is unavailable
                app.ModeCheckBoxes(1).Tooltip = 'Audio device could not be checked. Recording may be unavailable.';
                recordLabel.Tooltip = app.ModeCheckBoxes(1).Tooltip;
            end

            % execution output
            logHeader = uigridlayout(layout, [1 4], 'Padding', [0 0 0 0], ...
                'ColumnWidth', {'fit', 104, '1x', 160}, 'BackgroundColor', [1 1 1]);
            uilabel(logHeader, 'Text', 'Execution Log', 'FontWeight', 'bold', 'FontSize', 14);
            app.ClearLogButton = uibutton(logHeader, 'Text', 'Clear Log', ...
                'Icon', fullfile(iconPath, 'clear.svg'), 'BackgroundColor', [0.93 0.94 0.95], ...
                'ButtonPushedFcn', @(~, ~) app.clearLog());
            app.ElapsedLabel = uilabel(logHeader, 'Text', 'Elapsed: 00:00:00', ...
                'HorizontalAlignment', 'right', 'FontColor', [0.25 0.30 0.35]);
            app.ElapsedLabel.Layout.Column = 4;
            app.OutputTextArea = uitextarea(layout, 'Editable', false, ...
                'Value', {'Select modes and run the application.'}, ...
                'BackgroundColor', [0.96 0.97 0.98], 'FontName', 'Courier', 'FontSize', 10);

            % execution status and completed stages
            status = uigridlayout(layout, [1 2], 'Padding', [0 0 0 0], ...
                'ColumnWidth', {'1x', 160}, 'BackgroundColor', [1 1 1]);
            app.StatusLabel = uilabel(status, 'Text', 'Ready', 'FontWeight', 'bold', ...
                'FontColor', [0.20 0.36 0.50]);
            app.StageLabel = uilabel(status, 'Text', 'No Stages Started', ...
                'HorizontalAlignment', 'right', 'FontColor', [0.25 0.30 0.35]);
            app.ProgressBar = uigridlayout(layout, [1 2], 'ColumnWidth', {1, '1x'}, ...
                'Padding', [0 5 0 5], 'ColumnSpacing', 0, 'BackgroundColor', [1 1 1]);
            uilabel(app.ProgressBar, 'Text', '', 'BackgroundColor', [0.20 0.36 0.50]);
            uilabel(app.ProgressBar, 'Text', '', 'BackgroundColor', [0.89 0.92 0.94]);

            % run, stop and close buttons
            buttons = uigridlayout(layout, [1 3], 'Padding', [0 0 0 0], ...
                'ColumnWidth', {'1x', '1x', '1x'}, 'BackgroundColor', [1 1 1]);
            app.RunAppButton = uibutton(buttons, 'Text', 'Run', 'FontWeight', 'bold', ...
                'Icon', fullfile(iconPath, 'run.svg'), ...
                'Interruptible', 'on', ...
                'BackgroundColor', [0.20 0.36 0.50], 'FontColor', [1 1 1], ...
                'ButtonPushedFcn', @(~, ~) app.runApplication());
            app.StopAppButton = uibutton(buttons, 'Text', 'Stop', 'Enable', 'off', ...
                'Icon', fullfile(iconPath, 'stop.svg'), ...
                'BusyAction', 'queue', ...
                'BackgroundColor', [0.72 0.29 0.28], 'FontColor', [1 1 1], ...
                'ButtonPushedFcn', @(~, ~) app.stopApplication());
            app.CloseAppButton = uibutton(buttons, 'Text', 'Close', ...
                'Icon', fullfile(iconPath, 'close.svg'), ...
                'BackgroundColor', [0.93 0.94 0.95], ...
                'ButtonPushedFcn', @(~, ~) app.closeApplication());
        end
    end

    methods (Access = public)
        % constructor for the gui class
        function app = gui
            try
                createComponents(app);
                app.UIFigure.Visible = 'on';
            catch ME
                if isempty(app.UIFigure) || ~isvalid(app.UIFigure)
                    rethrow(ME);
                end
                app.UIFigure.Visible = 'on';
                uialert(app.UIFigure, ME.message, 'Unable to start ANC', 'Icon', 'error');
            end
        end

        % destructor for the gui class
        function delete(app)
            delete(app.Windows(isvalid(app.Windows)));
            if ~isempty(app.UIFigure) && isvalid(app.UIFigure)
                delete(app.UIFigure);
            end
        end
    end
end
