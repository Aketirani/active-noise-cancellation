classdef gui < matlab.apps.AppBase
% Graphical User Interface
%
% Properties:
%   - UIFigure       : main figure window
%   - ModeCheckBoxes : checkboxes for the four execution modes
%   - RunAppButton   : button for running the application
%   - CloseAppButton : button for closing the application
%   - Config         : configuration struct
%   - OutputTextArea : area for displaying logs and output
%   - Windows        : secondary figure windows
%   - Running        : indicates whether the application is running

    properties (Access = private)
        UIFigure       matlab.ui.Figure
        ModeCheckBoxes matlab.ui.control.CheckBox
        RunAppButton   matlab.ui.control.Button
        CloseAppButton matlab.ui.control.Button
        Config         struct
        OutputTextArea matlab.ui.control.TextArea
        Windows        matlab.ui.Figure
        Running        logical = false
    end

    methods (Access = private)
        % create a secondary window relative to the main window
        function window = createWindow(app, title, size)
            pos = app.UIFigure.Position;
            window = uifigure('Name', title, 'Position', [pos(1:2)+[10 40], size], ...
                'Color', [1 1 1], 'Resize', 'off');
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

        % display plots and allow navigation
        function showVisuals(app)
            window = app.createWindow('Visuals', [850 650]);
            layout = uigridlayout(window, [3 1], 'RowHeight', {'1x', 24, 34}, ...
                'Padding', [15 15 15 15], 'BackgroundColor', [1 1 1]);
            plotImage = uiimage(layout, 'ScaleMethod', 'fit');
            counter = uilabel(layout, 'HorizontalAlignment', 'center');
            nav = uigridlayout(layout, [1 3], 'Padding', [0 0 0 0], ...
                'ColumnWidth', {'1x', '1x', '1x'}, 'BackgroundColor', [1 1 1]);
            uibutton(nav, 'Text', 'Previous', 'ButtonPushedFcn', @(~, ~) showImage(-1));
            uibutton(nav, 'Text', 'Next', 'ButtonPushedFcn', @(~, ~) showImage(1));
            uibutton(nav, 'Text', 'Close', 'ButtonPushedFcn', @(~, ~) close(window));

            figIndex = 1;
            numPlots = 6;
            showImage(0);

            % show the requested plot, wrapping at either end
            function showImage(direction)
                figIndex = mod(figIndex-1+direction, numPlots)+1;
                figName = sprintf('fig%d', figIndex);
                counter.Text = sprintf('%d/%d', figIndex, numPlots);
                try
                    plotImage.ImageSource = imread(fullfile(app.Config.plot_path, app.Config.(figName)));
                catch
                    plotImage.ImageSource = '';
                    counter.Text = sprintf('%d/%d - Plot unavailable', figIndex, numPlots);
                end
            end
        end

        % run application based on selected modes
        function runApplication(app)
            if app.Running
                return
            end
            modes = [app.ModeCheckBoxes.Value];
            if ~any(modes)
                app.logMessage('Select at least one mode.');
                return
            end

            app.setRunning(true);
            runCleanup = onCleanup(@() app.setRunning(false));
            try
                app.logMessage('Running application...');
                anc(modes(1), modes(2), modes(3), modes(4), @(message) app.logMessage(message));
                app.logMessage('Application completed successfully.');
            catch ME
                app.logMessage(['Error: ', ME.message]);
            end
        end

        % disable controls while the application is running
        function setRunning(app, running)
            app.Running = running;
            state = 'on';
            if running
                state = 'off';
            end
            set(app.ModeCheckBoxes, 'Enable', state);
            set([app.RunAppButton, app.CloseAppButton], 'Enable', state);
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
            app.UIFigure = uifigure('Visible', 'off', 'Position', [100 100 450 550], ...
                'Name', 'ANC GUI', 'Color', [1 1 1], 'Resize', 'off', ...
                'CloseRequestFcn', @(~, ~) app.closeApplication());
            app.Config = loadconfig();

            layout = uigridlayout(app.UIFigure, [8 1], ...
                'RowHeight', {170, 45, 22, 22, 22, 22, '1x', 34}, ...
                'Padding', [18 18 18 18], 'RowSpacing', 8, 'BackgroundColor', [1 1 1]);

            % display header image and information
            header = uiimage(layout, 'ScaleMethod', 'fit');
            try
                header.ImageSource = fullfile(app.Config.image_path, app.Config.image1);
            catch
                warning('Failed to load ANC header image.');
            end
            uilabel(layout, 'Text', 'Evaluate active noise cancellation algorithms using simulations and noisy speech.', ...
                'WordWrap', 'on', 'HorizontalAlignment', 'center', 'FontColor', [0.25 0.30 0.35]);

            % execution modes in pipeline order
            labels = {'Record audio', 'Simulate filters', 'Optimize parameters', 'Noise reduction'};
            tips = {'Record four seconds of audio from a microphone.', ...
                'Compare adaptive filter performance on simulated signals.', ...
                'Find optimal filter parameters.', ...
                'Reduce noise using the default speech signal or recording.'};
            for i = 1:numel(labels)
                app.ModeCheckBoxes(i) = uicheckbox(layout, 'Text', labels{i}, 'Tooltip', tips{i});
            end

            % execution output
            app.OutputTextArea = uitextarea(layout, 'Editable', false, ...
                'Value', {'Select modes and run the application.'}, ...
                'BackgroundColor', [0.96 0.97 0.98], 'FontName', 'Courier', 'FontSize', 10);

            % run and close buttons
            buttons = uigridlayout(layout, [1 2], 'Padding', [0 0 0 0], ...
                'ColumnWidth', {'1x', '1x'}, 'BackgroundColor', [1 1 1]);
            app.RunAppButton = uibutton(buttons, 'Text', 'Run Application', 'FontWeight', 'bold', ...
                'BackgroundColor', [0.20 0.36 0.50], 'FontColor', [1 1 1], ...
                'ButtonPushedFcn', @(~, ~) app.runApplication());
            app.CloseAppButton = uibutton(buttons, 'Text', 'Close Application', ...
                'BackgroundColor', [0.93 0.94 0.95], ...
                'ButtonPushedFcn', @(~, ~) app.closeApplication());

            % menu options
            menu = uimenu(app.UIFigure, 'Text', 'Menu');
            uimenu(menu, 'Text', 'Data', 'MenuSelectedFcn', @(~, ~) app.showDataDescriptions());
            uimenu(menu, 'Text', 'Visuals', 'MenuSelectedFcn', @(~, ~) app.showVisuals());
            uimenu(menu, 'Text', 'About', 'MenuSelectedFcn', @(~, ~) app.showAbout());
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
