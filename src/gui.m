classdef gui < matlab.apps.AppBase
% Graphical User Interface
%
% Properties:
%   - UIFigure       : main figure window
%   - ModeCheckBoxes : checkboxes for the four execution modes
%   - RunAppButton   : button for running the application
%   - StopAppButton  : button for stopping the application
%   - CloseAppButton : button for closing the application
%   - MenuBar        : menu for secondary windows
%   - Config         : configuration struct
%   - OutputTextArea : area for displaying logs and output
%   - Windows        : secondary figure windows
%   - Running        : indicates whether the application is running
%   - StopRequested  : indicates whether execution should stop

    properties (Access = private)
        UIFigure       matlab.ui.Figure
        ModeCheckBoxes matlab.ui.control.CheckBox
        RunAppButton   matlab.ui.control.Button
        StopAppButton  matlab.ui.control.Button
        CloseAppButton matlab.ui.control.Button
        MenuBar        matlab.ui.container.Menu
        Config         struct
        OutputTextArea matlab.ui.control.TextArea
        Windows        matlab.ui.Figure
        Running        logical = false
        StopRequested  logical = false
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
            uibutton(layout, 'Text', 'Close', 'ButtonPushedFcn', @(~, ~) close(window));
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
            window = app.createWindow('Visuals', [850 650]);
            plotviewer(window, files);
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
            app.setRunning(true);
            runCleanup = onCleanup(@() app.setRunning(false));
            try
                anc(modes(1), modes(2), modes(3), modes(4), ...
                    @(message) app.logMessage(message), @() app.checkStop());
                app.StopAppButton.Enable = 'off';
                app.logMessage('Application completed successfully.');
            catch ME
                app.StopAppButton.Enable = 'off';
                if strcmp(ME.identifier, 'ANC:Stopped')
                    app.logMessage(ME.message);
                else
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
            set([app.RunAppButton, app.CloseAppButton], 'Enable', state);
            app.MenuBar.Enable = state;
        end

        % request cancellation at the next safe point
        function stopApplication(app)
            if app.Running && ~app.StopRequested
                app.StopRequested = true;
                app.StopAppButton.Enable = 'off';
                app.logMessage('Stopping application...');
            end
        end

        % process pending callbacks and stop if requested
        function checkStop(app)
            drawnow limitrate
            if app.StopRequested
                error('ANC:Stopped', 'Application stopped by user.');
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
            scroll(app.OutputTextArea, 'bottom');
            drawnow;
        end

        % create all UI components
        function createComponents(app)
            app.UIFigure = windowstyle('ANC GUI', [650 550]);
            app.UIFigure.CloseRequestFcn = @(~, ~) app.closeApplication();
            app.Config = loadconfig();

            layout = uigridlayout(app.UIFigure, [8 1], ...
                'RowHeight', {170, 26, 22, 22, 22, 22, '1x', 34}, ...
                'Padding', [18 18 18 18], 'RowSpacing', 8, 'BackgroundColor', [1 1 1]);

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
            labels = {'Record audio', 'Simulate filters', 'Optimize parameters', 'Noise reduction'};
            tips = {'Record audio from a microphone.', ...
                'Compare adaptive filter performance on simulated signals.', ...
                'Find optimal filter parameters.', ...
                'Reduce noise using the default speech or a recording from the same run.'};
            for i = 1:numel(labels)
                app.ModeCheckBoxes(i) = uicheckbox(layout, 'Text', labels{i}, 'Tooltip', tips{i});
            end

            % execution output
            app.OutputTextArea = uitextarea(layout, 'Editable', false, ...
                'Value', {'Select modes and run the application.'}, ...
                'BackgroundColor', [0.96 0.97 0.98], 'FontName', 'Courier', 'FontSize', 10);

            % run, stop and close buttons
            buttons = uigridlayout(layout, [1 3], 'Padding', [0 0 0 0], ...
                'ColumnWidth', {'1x', '1x', '1x'}, 'BackgroundColor', [1 1 1]);
            app.RunAppButton = uibutton(buttons, 'Text', 'Run Application', 'FontWeight', 'bold', ...
                'BackgroundColor', [0.20 0.36 0.50], 'FontColor', [1 1 1], ...
                'ButtonPushedFcn', @(~, ~) app.runApplication());
            app.StopAppButton = uibutton(buttons, 'Text', 'Stop Application', 'Enable', 'off', ...
                'BackgroundColor', [0.96 0.88 0.86], 'FontColor', [0.55 0.20 0.18], ...
                'ButtonPushedFcn', @(~, ~) app.stopApplication());
            app.CloseAppButton = uibutton(buttons, 'Text', 'Close Application', ...
                'BackgroundColor', [0.93 0.94 0.95], ...
                'ButtonPushedFcn', @(~, ~) app.closeApplication());

            % menu options
            app.MenuBar = uimenu(app.UIFigure, 'Text', 'Menu');
            uimenu(app.MenuBar, 'Text', 'Data', 'MenuSelectedFcn', @(~, ~) app.showDataDescriptions());
            uimenu(app.MenuBar, 'Text', 'Visuals', 'MenuSelectedFcn', @(~, ~) app.showVisuals());
            uimenu(app.MenuBar, 'Text', 'About', 'MenuSelectedFcn', @(~, ~) app.showAbout());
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
