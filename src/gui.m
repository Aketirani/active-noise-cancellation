classdef gui < matlab.apps.AppBase
% Graphical User Interface

    properties (Access = private)
        UIFigure          matlab.ui.Figure
        ModeSelected      logical = false(1, 4)
        ModeButtons       matlab.ui.control.Button
        RunAppButton      matlab.ui.control.Button
        StopAppButton     matlab.ui.control.Button
        CloseAppButton    matlab.ui.control.Button
        ClearLogButton    matlab.ui.control.Button
        NavigationButtons matlab.ui.control.Button
        AboutMenu         matlab.ui.container.Menu
        StatusLabel       matlab.ui.control.Label
        StatusIndicator   matlab.ui.control.Lamp
        ElapsedLabel      matlab.ui.control.Label
        StageLabel        matlab.ui.control.Label
        ProgressBar       matlab.ui.container.GridLayout
        AudioAvailable    logical = true
        RunStarted        uint64 = uint64(0)
        LastUpdate        double = -Inf
        StageCount        double = 0
        StageIndex        double = 0
        Config            struct
        Parameters        struct
        IconPath          char
        OutputTextArea    matlab.ui.control.TextArea
        MainPanel         matlab.ui.container.Panel
        PagePanel         matlab.ui.container.Panel
        Running           logical = false
        StopRequested     logical = false
    end

    properties (Constant, Access = private)
        AccentColor = [0.20 0.36 0.50]
        TextColor = [0.12 0.16 0.23]
        MutedColor = [0.25 0.30 0.35]
        SectionColor = [0.94 0.96 0.98]
    end

    methods (Access = private)
        % display a resource page without replacing the main screen
        function content = createPage(app, title)
            delete(app.PagePanel.Children);
            app.MainPanel.Visible = 'off';
            root = app.MainPanel.Parent;
            root.RowHeight = {1, '1x'};
            app.PagePanel.Visible = 'on';
            layout = uigridlayout(app.PagePanel, [2 1], 'RowHeight', {34, '1x'}, ...
                'Padding', [16 16 16 16], 'RowSpacing', 8, 'BackgroundColor', [1 1 1]);
            header = uigridlayout(layout, [1 3], 'ColumnWidth', {90, '1x', 90}, ...
                'Padding', [0 0 0 0], 'BackgroundColor', [1 1 1]);
            uibutton(header, 'Text', 'Back', 'Icon', fullfile(app.IconPath, 'previous.svg'), ...
                'BackgroundColor', [0.96 0.97 0.98], 'FontColor', app.AccentColor, ...
                'ButtonPushedFcn', @(~, ~) app.showMain());
            uilabel(header, 'Text', title, 'FontSize', 20, 'FontWeight', 'bold', ...
                'HorizontalAlignment', 'center', 'FontColor', app.TextColor);
            content = uipanel(layout, 'BorderType', 'none', 'BackgroundColor', [1 1 1]);
        end

        % restore the existing execution screen
        function showMain(app)
            app.PagePanel.Visible = 'off';
            root = app.MainPanel.Parent;
            root.RowHeight = {'1x', 1};
            app.MainPanel.Visible = 'on';
            delete(app.PagePanel.Children);
        end

        % display structured information
        function showInfo(app, title, content)
            if app.Running
                return
            end
            page = app.createPage(title);
            info = uigridlayout(page, [size(content, 1)+1 2], ...
                'RowHeight', [repmat({56}, 1, size(content, 1)), {'1x'}], ...
                'ColumnWidth', {105, '1x'}, 'Padding', [12 8 12 8], ...
                'BackgroundColor', [1 1 1]);
            for i = 1:size(content, 1)
                uilabel(info, 'Text', content{i,1}, 'FontWeight', 'bold', ...
                    'FontColor', app.AccentColor, 'WordWrap', 'on');
                uilabel(info, 'Text', content{i,2}, 'WordWrap', 'on');
            end
        end

        % show data descriptions
        function showDataDescriptions(app)
            content = {'Filter',    'Primary path impulse response.'; ...
                       'Noise',     'Reference noise used to evaluate noise reduction.'; ...
                       'Recording', 'Audio captured from the microphone.'; ...
                       'Speech',    'Clean speech used for noisy speech processing.'};
            app.showInfo('Data', content);
        end

        % show about information
        function showAbout(app)
            content = {'Project',     'Active Noise Cancellation'; ...
                       'Author',      'Aria Forsing Ketirani'; ...
                       'Description', 'This project explores the applications of ANC methodology through implementation in MATLAB.'; ...
                       'Copyright',   '© 2024'};
            app.showInfo('About', content);
        end

        % display editable execution parameters
        function showParameters(app)
            if app.Running
                return
            end
            page = app.createPage('Parameters');
            layout = uigridlayout(page, [3 1], 'RowHeight', {'1x', 20, 32}, ...
                'Padding', [0 0 0 0], 'RowSpacing', 4, 'BackgroundColor', [1 1 1]);

            rows = {
                'Simulate Filters', '', '';
                'simulation__T', 'Iterations', 'Samples per experiment.';
                'simulation__N', 'Experiments', 'Number of repeated experiments.';
                'simulation__lengths__W', 'Wiener Filter Length', 'Number of filter coefficients.';
                'simulation__lengths__LMS', 'LMS Filter Length', 'Number of filter coefficients.';
                'simulation__filters__LMS', 'LMS Step Size', 'Adaptation rate.';
                'simulation__lengths__NLMS', 'NLMS Filter Length', 'Number of filter coefficients.';
                'simulation__filters__NLMS', 'NLMS Step Size', 'Adaptation rate.';
                'simulation__lengths__RLS', 'RLS Filter Length', 'Number of filter coefficients.';
                'simulation__filters__RLS', 'RLS Forgetting Factor', 'Exponential weighting.';
                'simulation__lengths__FxLMS', 'FxLMS Filter Length', 'Number of filter coefficients.';
                'simulation__filters__FxLMS', 'FxLMS Step Size', 'Adaptation rate.';
                'simulation__lengths__FxNLMS', 'FxNLMS Filter Length', 'Number of filter coefficients.';
                'simulation__filters__FxNLMS', 'FxNLMS Step Size', 'Adaptation rate.';
                'simulation__lengths__FxRLS', 'FxRLS Filter Length', 'Number of filter coefficients.';
                'simulation__filters__FxRLS', 'FxRLS Forgetting Factor', 'Exponential weighting.';
                'Optimize Parameters', '', '';
                'optimization__alg', 'Algorithm', 'Algorithm to optimize.';
                'optimization__T', 'Iterations', 'Samples per experiment.';
                'optimization__N', 'Experiments', 'Number of repeated experiments.';
                'optimization__L_vec', 'Filter Lengths', 'Candidates (comma separated).';
                'optimization__mu_vec', 'Step Sizes', 'Candidates for LMS/NLMS variants.';
                'optimization__beta_vec', 'Forgetting Factors', 'Candidates for RLS variants.';
                'Noise Reduction', '', '';
                'noise__sample', 'Speech Sample', 'Used unless recording in this run.';
                'noise__intensity', 'Noise Intensity (%)', 'Reference noise level.';
                'noise__L', 'Filter Length', 'Number of filter coefficients.';
                'noise__filters__LMS', 'LMS Step Size', 'Adaptation rate.';
                'noise__filters__NLMS', 'NLMS Step Size', 'Adaptation rate.';
                'noise__filters__RLS', 'RLS Forgetting Factor', 'Exponential weighting.';
                'noise__filters__FxLMS', 'FxLMS Step Size', 'Adaptation rate.';
                'noise__filters__FxNLMS', 'FxNLMS Step Size', 'Adaptation rate.';
                'noise__filters__FxRLS', 'FxRLS Forgetting Factor', 'Exponential weighting.';
                'noise__play', 'Playback Signal', 'Signal to play after noise reduction.';
                'Record Audio', '', '';
                'recording__d', 'Recording Duration (s)', 'Length of recording.';
                'recording__p', 'Play Recording', 'Play audio after recording.';
            };
            heights = repmat({32}, 1, size(rows, 1));
            heights(cellfun('isempty', rows(:, 2))) = {24};
            form = uigridlayout(layout, [size(rows, 1) 2], ...
                'RowHeight', heights, 'ColumnWidth', {'1x', 240}, ...
                'Padding', [8 4 8 4], 'RowSpacing', 4, 'Scrollable', 'on', ...
                'BackgroundColor', app.SectionColor);

            message = uilabel(layout, 'Text', 'Changes take effect when you click Apply.', ...
                'FontColor', app.MutedColor, 'HorizontalAlignment', 'center');
            fields = struct();
            resets = struct();
            applies = struct();
            modeNames = {'simulation', 'optimization', 'noise', 'recording'};
            modeIndex = 0;
            for i = 1:size(rows, 1)
                key = rows{i, 1};
                if isempty(rows{i, 2})
                    heading = uilabel(form, 'Text', key, 'FontWeight', 'bold', ...
                        'FontSize', 14, 'FontColor', app.AccentColor);
                    heading.Layout.Row = i;
                    heading.Layout.Column = 1;
                    modeIndex = modeIndex + 1;
                    actions = uigridlayout(form, [1 2], 'ColumnWidth', {'1x', '1x'}, ...
                        'Padding', [0 0 0 0], 'ColumnSpacing', 4, 'BackgroundColor', app.SectionColor);
                    actions.Layout.Row = i;
                    actions.Layout.Column = 2;
                    resets.(modeNames{modeIndex}) = uibutton(actions, 'Text', 'Reset', ...
                        'FontColor', app.AccentColor, 'BackgroundColor', [0.96 0.97 0.98]);
                    applies.(modeNames{modeIndex}) = uibutton(actions, 'Text', 'Apply', ...
                        'FontColor', app.AccentColor, 'BackgroundColor', [0.96 0.97 0.98]);
                    continue
                end
                info = uilabel(form, 'Text', sprintf('<b>%s:</b> %s', rows{i, 2}, rows{i, 3}), ...
                    'Interpreter', 'html', 'FontSize', 12, 'WordWrap', 'off', 'FontColor', app.TextColor);
                info.Layout.Row = i;
                info.Layout.Column = 1;
                parts = strsplit(key, '__');
                switch parts{end}
                    case 'sample'
                        field = uidropdown(form, 'Items', {'Female Voice', 'Male Voice'}, 'ItemsData', {'speech', 'rec'});
                    case 'intensity'
                        field = uieditfield(form, 'numeric', 'Limits', [25 150]);
                    case 'p'
                        field = uidropdown(form, 'Items', {'Off', 'On'}, 'ItemsData', [0 1]);
                    case 'alg'
                        field = uidropdown(form, ...
                            'Items', {'Wiener', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'}, ...
                            'ItemsData', {'W', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'});
                    case 'play'
                        field = uidropdown(form, 'Items', {'None', 'Speech', 'Noise', 'Noisy Speech', ...
                            'Ideal Noise-Free', 'Wiener', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'}, ...
                            'ItemsData', {'none', 's', 'fx', 'd', 'dfx', 'w', 'lms', 'nlms', 'rls', 'fxlms', 'fxnlms', 'fxrls'});
                    case {'L_vec', 'mu_vec', 'beta_vec'}
                        field = uieditfield(form, 'text');
                    otherwise
                        field = uieditfield(form, 'numeric');
                end
                % Apply the browser's user-facing limits to numeric controls.
                if isa(field, 'matlab.ui.control.NumericEditField')
                    limits = [-Inf Inf];
                    integral = false;
                    if strcmp(parts{end}, 'T')
                        limits = [100 10000]; integral = true;
                    elseif strcmp(parts{end}, 'N')
                        limits = [1 200]; integral = true;
                    elseif numel(parts) == 3 && strcmp(parts{2}, 'lengths')
                        limits = [10 16]; integral = true;
                    elseif strcmp(key, 'noise__L')
                        limits = [4 16]; integral = true;
                    elseif strcmp(key, 'noise__intensity')
                        limits = [25 150]; integral = true;
                    elseif numel(parts) == 3 && strcmp(parts{1}, 'noise')
                        if endsWith(parts{end}, 'RLS')
                            limits = [0.99 0.999];
                            if strcmp(parts{end}, 'FxRLS'), limits(1) = 0.997; end
                        else
                            limits = [0.01 0.15];
                            if strcmp(parts{end}, 'FxLMS'), limits(2) = 0.4; end
                        end
                    elseif numel(parts) == 3 && strcmp(parts{1}, 'simulation')
                        limits = [0 Inf];
                        if endsWith(parts{end}, 'RLS'), limits(2) = 1;
                        elseif endsWith(parts{end}, 'NLMS'), limits(2) = 2; end
                    end
                    field.Value = getfield(app.Parameters, parts{:});
                    field.Limits = limits;
                    if numel(parts) == 3 && strcmp(parts{2}, 'filters') && strcmp(parts{1}, 'simulation')
                        field.LowerLimitInclusive = 'off';
                        if isfinite(limits(2)), field.UpperLimitInclusive = 'off'; end
                    end
                    if integral, field.RoundFractionalValues = 'on'; end
                end
                field.Layout.Row = i;
                field.Layout.Column = 2;
                field.ValueChangedFcn = @(~, ~) set(message, 'Text', 'Changes not applied.');
                fields.(key) = field;
            end
            fields.optimization__alg.ValueChangedFcn = @(~, ~) app.updateOptimizationFields(fields, message);
            app.fillParameters(fields, app.Parameters);
            for mode = modeNames
                key = mode{1};
                resets.(key).ButtonPushedFcn = @(~, ~) app.restoreParameters(fields, message, key);
                applies.(key).ButtonPushedFcn = @(~, ~) app.applyParameters(fields, message, key);
            end

            buttons = uigridlayout(layout, [1 1], 'ColumnWidth', {'1x'}, ...
                'Padding', [0 0 0 0], 'BackgroundColor', [1 1 1]);
            uibutton(buttons, 'Text', 'Apply All', 'BackgroundColor', [0.16 0.45 0.27], ...
                'FontColor', [1 1 1], 'FontWeight', 'bold', ...
                'ButtonPushedFcn', @(~, ~) app.applyParameters(fields, message));
        end

        % populate parameter fields using current or default values
        function fillParameters(app, fields, values, mode)
            names = fieldnames(fields);
            for i = 1:numel(names)
                name = names{i};
                parts = strsplit(name, '__');
                if nargin > 3 && ~strcmp(parts{1}, mode), continue; end
                value = getfield(values, parts{:});
                if any(strcmp(parts{end}, {'L_vec', 'mu_vec', 'beta_vec'}))
                    value = strrep(erase(mat2str(value), {'[', ']'}), ' ', ', ');
                end
                fields.(name).Value = value;
            end
            app.updateOptimizationFields(fields);
        end

        % enable only the candidate parameters used by the selected algorithm
        function updateOptimizationFields(~, fields, message)
            fields.optimization__mu_vec.Enable = any(strcmpi(fields.optimization__alg.Value, {'LMS', 'NLMS', 'FxLMS', 'FxNLMS'}));
            fields.optimization__beta_vec.Enable = any(strcmpi(fields.optimization__alg.Value, {'RLS', 'FxRLS'}));
            if nargin > 2
                message.Text = 'Changes not applied.';
            end
        end

        % restore defaults in the form without applying them
        function restoreParameters(app, fields, message, mode)
            app.fillParameters(fields, parameters(), mode);
            message.Text = 'Defaults restored. Click Apply to use them.';
        end

        % validate and apply parameters for subsequent runs
        function applyParameters(app, fields, message, mode)
            try
                values = app.Parameters;
                names = fieldnames(fields);
                for i = 1:numel(names)
                    name = names{i};
                    parts = strsplit(name, '__');
                    if nargin > 3 && ~strcmp(parts{1}, mode), continue; end
                    value = fields.(name).Value;
                    if any(strcmp(parts{end}, {'L_vec', 'mu_vec', 'beta_vec'}))
                        value = strtrim(value);
                        if startsWith(value, '[') && endsWith(value, ']')
                            value = strtrim(value(2:end-1));
                        end
                        value = str2double(regexp(value, '[,\s]+', 'split'));
                        if strcmp(fields.(name).Enable, 'off') && ...
                                (isempty(value) || any(~isfinite(value)) || any(value <= 0) || ...
                                numel(unique(value)) ~= numel(value) || ...
                                (strcmp(parts{end}, 'beta_vec') && any(value >= 1)))
                            continue
                        end
                    end
                    values = setfield(values, parts{:}, value);
                end
                app.Parameters = parameters(values, true);
                if nargin > 3
                    message.Text = 'Selected mode applied. Other edits are not applied.';
                else
                    message.Text = 'All parameters applied.';
                end
            catch ME
                message.Text = 'Parameters not applied.';
                uialert(app.UIFigure, ME.message, 'Invalid Parameters', 'Icon', 'error');
            end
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
            page = app.createPage('Plots');
            plotviewer(page, files, app.IconPath, app.Config.time_zone);
        end

        % display the configured result files
        function showResults(app)
            if app.Running
                return
            end
            page = app.createPage('Results');
            layout = uigridlayout(page, [1 1], 'Padding', [0 0 0 0], ...
                'BackgroundColor', [1 1 1]);
            tabs = uitabgroup(layout);
            names = {'Simulate Filters', 'Optimize Parameters', 'Noise Reduction'};
            for i = 1:numel(names)
                tab = uitab(tabs, 'Title', names{i}, 'BackgroundColor', [1 1 1]);
                content = uigridlayout(tab, [2 1], 'RowHeight', {24, '1x'}, ...
                    'BackgroundColor', [1 1 1]);
                file = fullfile(app.Config.res_path, app.Config.(sprintf('res%d', i)));
                if ~isfile(file)
                    uilabel(content, 'Text', 'No results available.', 'HorizontalAlignment', 'center');
                    continue
                end
                try
                    info = dir(file);
                    uilabel(content, 'Text', ['File Updated: ', filetimestamp(info, app.Config.time_zone)], 'FontColor', app.MutedColor);
                    data = readtable(file, 'VariableNamingRule', 'preserve');
                    if ismember('MSE', data.Properties.VariableNames)
                        errorColumns = {'MSE'};
                        if ismember('Error', data.Properties.VariableNames) && isnumeric(data.Error) && all(isnan(data.Error))
                            data.Error = [];
                        end
                    else
                        errorColumns = {'Error'};
                    end
                    for name = errorColumns
                        key = name{1};
                        if ismember(key, data.Properties.VariableNames) && isnumeric(data.(key))
                            values = data.(key);
                            display = compose('%.4e', values);
                            display(~isfinite(values)) = "Unstable";
                            data.(key) = display;
                        end
                    end
                    for name = {'Step Size', 'Forgetting Factor'}
                        key = name{1};
                        if ismember(key, data.Properties.VariableNames) && isnumeric(data.(key))
                            values = data.(key);
                            display = compose('%g', values);
                            display(isnan(values)) = "—";
                            data.(key) = display;
                        end
                    end
                    uitable(content, 'Data', data, 'ColumnName', data.Properties.VariableNames, ...
                        'ColumnWidth', 'auto');
                catch ME
                    uilabel(content, 'Text', ['Unable to read results: ', ME.message], 'WordWrap', 'on');
                end
            end
        end

        % clear the displayed log
        function clearLog(app)
            app.OutputTextArea.Value = {''};
        end

        % highlight selected modes and enable Run when a mode is selected
        function updateSelection(app)
            for i = 1:numel(app.ModeButtons)
                if app.ModeSelected(i)
                    app.ModeButtons(i).BackgroundColor = [0.84 0.90 0.96];
                    app.ModeButtons(i).FontWeight = 'bold';
                else
                    app.ModeButtons(i).BackgroundColor = [1 1 1];
                    app.ModeButtons(i).FontWeight = 'normal';
                end
            end
            app.RunAppButton.Enable = ~app.Running && any(app.ModeSelected);
        end

        % toggle a mode via its label or icon
        function toggleMode(app, index)
            if app.Running
                return
            end
            if index == 4
                app.refreshAudio();
            end
            if index ~= 4 || app.AudioAvailable
                app.ModeSelected(index) = ~app.ModeSelected(index);
            end
            app.updateSelection();
        end

        % check the microphone again when its mode button is clicked
        function refreshAudio(app)
            app.AudioAvailable = true;
            tip = 'Record audio from a microphone.';
            try
                app.AudioAvailable = audiodevinfo(1) > 0;
            catch
                tip = 'Audio device could not be checked. Recording may be unavailable.';
            end
            if app.AudioAvailable
                app.ModeButtons(4).FontColor = app.AccentColor;
            else
                tip = 'No audio input device detected. Click Record Audio to check again.';
                app.ModeButtons(4).FontColor = [0.5 0.5 0.5];
                app.ModeSelected(4) = false;
            end
            app.ModeButtons(4).Tooltip = tip;
        end

        % run application based on selected modes
        function runApplication(app)
            modes = app.ModeSelected;
            if app.Running || ~any(modes)
                return
            end

            app.OutputTextArea.Value = {''};
            app.StopRequested = false;
            app.StageCount = nnz(modes);
            app.StageIndex = 0;
            app.setProgress(0);
            app.StageLabel.Text = sprintf('0/%d Stages Completed', app.StageCount);
            app.setStatus('Running', app.AccentColor);
            app.RunStarted = tic;
            app.LastUpdate = -Inf;
            app.ElapsedLabel.Text = 'Elapsed: 00:00:00';
            runCleanup = onCleanup(@() app.setRunning(false));
            try
                app.setRunning(true);
                app.Config = loadconfig();
                anc(modes(4), modes(1), modes(2), modes(3), ...
                    @(message) app.reportProgress(message), @() app.checkStop(), app.Parameters, app.Config);
                app.StopAppButton.Enable = 'off';
                app.setProgress(app.StageCount);
                app.StageLabel.Text = sprintf('%d/%d Stages Completed', app.StageCount, app.StageCount);
                app.setStatus('Completed', [0.16 0.45 0.27]);
                app.updateElapsed();
            catch ME
                app.StopAppButton.Enable = 'off';
                if strcmp(ME.identifier, 'ANC:Stopped')
                    app.setStatus('Stopped', [0.55 0.32 0.12]);
                    if ~any(startsWith(app.OutputTextArea.Value, 'Status '))
                        app.logMessage(ME.message);
                    end
                else
                    app.setStatus('Failed', [0.65 0.20 0.18]);
                    if ~any(startsWith(app.OutputTextArea.Value, 'Status '))
                        app.logMessage(['Error: ', ME.message]);
                    end
                end
                app.updateElapsed();
            end
        end

        % disable controls while the application is running
        function setRunning(app, running)
            wasRunning = app.Running;
            app.Running = running;
            state = 'on';
            app.StopAppButton.Enable = 'off';
            if running
                state = 'off';
                app.StopAppButton.Enable = 'on';
            end
            set(app.ModeButtons, 'Enable', state);
            set([app.CloseAppButton, app.ClearLogButton, app.NavigationButtons], 'Enable', state);
            app.AboutMenu.Enable = state;
            app.updateSelection();
            if wasRunning && ~running && ~any(strcmp(app.StatusLabel.Text, {'Completed', 'Stopped', 'Failed'}))
                app.updateElapsed();
                app.setStatus('Interrupted', [0.55 0.32 0.12]);
                app.OutputTextArea.Value = [app.OutputTextArea.Value(:); {'Application interrupted.'}];
            end
        end

        % request cancellation at the next safe point
        function stopApplication(app)
            if app.Running && ~app.StopRequested && app.StopAppButton.Enable
                app.StopRequested = true;
                app.StopAppButton.Enable = 'off';
                app.setStatus('Stopping', [0.55 0.32 0.12]);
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

        % report stage progress using the structured pipeline messages
        function reportProgress(app, message)
            section = regexp(message, '^\[\d+\] (.+)$', 'tokens', 'once');
            if ~isempty(section) && ~strcmp(section{1}, 'DATA AND PARAMETERS')
                app.StageIndex = app.StageIndex + 1;
                completed = app.StageIndex - 1;
                app.setProgress(completed);
                app.StageLabel.Text = sprintf('%d/%d Stages Completed', completed, app.StageCount);
                app.StatusLabel.Text = ['Running: ', section{1}];
            elseif startsWith(message, 'Progress:')
                app.StatusLabel.Text = message;
            elseif startsWith(message, 'Saving ')
                app.StatusLabel.Text = erase(message, '...');
            end
            app.logMessage(message);
        end

        % update the status text and its indicator together
        function setStatus(app, message, color)
            app.StatusLabel.Text = message;
            app.StatusLabel.FontColor = color;
            app.StatusIndicator.Color = color;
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

        % request a safe stop if the window is closed while running
        function closeApplication(app)
            if app.Running
                app.stopApplication();
            else
                delete(app);
            end
        end

        % append execution messages
        function logMessage(app, message)
            if numel(app.OutputTextArea.Value) == 1 && isempty(app.OutputTextArea.Value{1})
                app.OutputTextArea.Value = {message};
            else
                app.OutputTextArea.Value = [app.OutputTextArea.Value(:); {message}];
            end
            if app.Running
                app.updateElapsed();
            end
            scroll(app.OutputTextArea, 'bottom');
            drawnow
        end

        % maintain readable dimensions while permitting resizing
        function resizeWindow(~, window, minimum)
            pos = window.Position;
            dimensions = max(pos(3:4), minimum);
            if any(dimensions ~= pos(3:4))
                window.Position = [pos(1:2), dimensions];
            end
        end

        % create a consistent section with an aligned heading
        function [section, heading] = createSection(app, parent, title)
            background = app.SectionColor;
            section = uigridlayout(parent, [2 1], 'RowHeight', {20, '1x'}, ...
                'Padding', [8 5 8 5], 'RowSpacing', 4, 'BackgroundColor', background);
            heading = uigridlayout(section, [1 1], 'Padding', [0 0 0 0], ...
                'ColumnSpacing', 6, 'BackgroundColor', background);
            uilabel(heading, 'Text', title, 'FontWeight', 'bold', 'FontSize', 14, ...
                'FontColor', app.AccentColor);
        end

        % create all UI components
        function createComponents(app)
            app.UIFigure = windowstyle('ANC GUI', [760 650]);
            app.UIFigure.CloseRequestFcn = @(~, ~) app.closeApplication();
            app.Config = loadconfig();
            app.Parameters = parameters();
            app.IconPath = fullfile(app.Config.image_path, 'icons');
            minimum = min([740 640], app.UIFigure.Position(3:4));
            app.AboutMenu = uimenu(app.UIFigure, 'Text', 'About', ...
                'MenuSelectedFcn', @(~, ~) app.showAbout());

            root = uigridlayout(app.UIFigure, [2 1], 'RowHeight', {'1x', 1}, ...
                'Padding', [0 0 0 0], 'RowSpacing', 0, 'BackgroundColor', [1 1 1]);
            app.MainPanel = uipanel(root, 'BorderType', 'none', 'BackgroundColor', [1 1 1]);
            app.PagePanel = uipanel(root, 'BorderType', 'none', 'BackgroundColor', [1 1 1], ...
                'Visible', 'off');
            layout = uigridlayout(app.MainPanel, [9 1], ...
                'RowHeight', {36, 120, 32, 82, 82, '1x', 26, 18, 38}, ...
                'Padding', [16 16 16 16], 'RowSpacing', 8, 'BackgroundColor', [1 1 1], ...
                'Scrollable', 'on');

            if app.UIFigure.Position(4) < 640
                layout.RowHeight{6} = 144;
            end

            if app.UIFigure.Position(3) < 740
                layout.ColumnWidth = {708};
            end

            % display header title, image and information
            uilabel(layout, 'Text', 'Active Noise Cancellation', 'FontSize', 22, ...
                'FontWeight', 'bold', 'HorizontalAlignment', 'center', 'FontColor', app.TextColor);
            header = uiimage(layout, 'ScaleMethod', 'fit');
            try
                header.ImageSource = fullfile(app.Config.image_path, app.Config.image1);
            catch
                warning('Failed to load ANC header image.');
            end
            uilabel(layout, 'Text', 'Evaluate active noise cancellation algorithms using simulations and noisy speech.', ...
                'WordWrap', 'off', 'HorizontalAlignment', 'center', 'FontSize', 15, ...
                'FontColor', app.TextColor);

            % execution modes in pipeline order
            section = app.createSection(layout, 'Execution Modes');
            modes = uigridlayout(section, [1 4], 'RowHeight', {'1x'}, ...
                'ColumnWidth', {'1x', '1x', '1x', '1x'}, 'Padding', [0 0 0 0], ...
                'BackgroundColor', section.BackgroundColor);
            labels = {'Simulate Filters', 'Optimize Parameters', 'Noise Reduction', 'Record Audio'};
            icons = {'simulation.svg', 'optimization.svg', 'reduction.svg', 'record.svg'};
            tips = {'Compare adaptive filter performance on simulated signals.', ...
                'Find optimal filter parameters.', ...
                'Reduce noise using a speech sample or a recording from the same run.', ...
                'Record audio from a microphone.'};
            for i = 1:numel(labels)
                app.ModeButtons(i) = uibutton(modes, 'Text', labels{i}, ...
                    'Icon', fullfile(app.IconPath, icons{i}), 'IconAlignment', 'top', ...
                    'BackgroundColor', [1 1 1], 'FontColor', app.AccentColor, ...
                    'Tooltip', tips{i}, 'ButtonPushedFcn', @(~, ~) app.toggleMode(i));
            end

            % navigation for project resources
            section = app.createSection(layout, 'Project Resources');
            navigation = uigridlayout(section, [1 4], 'Padding', [0 0 0 0], ...
                'ColumnWidth', {'1x', '1x', '1x', '1x'}, 'BackgroundColor', section.BackgroundColor);
            names = {'Data', 'Parameters', 'Results', 'Plots'};
            menuIcons = {'data.svg', 'parameters.svg', 'results.svg', 'plots.svg'};
            callbacks = {@(~, ~) app.showDataDescriptions(), @(~, ~) app.showParameters(), ...
                @(~, ~) app.showResults(), @(~, ~) app.showVisuals()};
            for i = 1:numel(names)
                app.NavigationButtons(i) = uibutton(navigation, 'Text', names{i}, ...
                    'Icon', fullfile(app.IconPath, menuIcons{i}), 'IconAlignment', 'top', ...
                    'BackgroundColor', [1 1 1], 'FontColor', app.AccentColor, ...
                    'ButtonPushedFcn', callbacks{i});
            end

            % execution output
            [section, logHeader] = app.createSection(layout, 'Execution Log');
            section.RowHeight{1} = 30;
            logHeader.ColumnWidth = {'1x', 160, 30};
            app.ElapsedLabel = uilabel(logHeader, 'Text', 'Elapsed: 00:00:00', ...
                'HorizontalAlignment', 'right', 'FontColor', app.MutedColor);
            app.ClearLogButton = uibutton(logHeader, 'Text', '', ...
                'Icon', fullfile(app.IconPath, 'clear.svg'), ...
                'BackgroundColor', [0.96 0.97 0.98], 'Tooltip', 'Clear Log', ...
                'ButtonPushedFcn', @(~, ~) app.clearLog());
            app.OutputTextArea = uitextarea(section, 'Editable', false, ...
                'Value', {'Select modes and run the application.'}, ...
                'BackgroundColor', [0.97 0.98 0.99], 'FontColor', app.TextColor, ...
                'FontName', 'Courier', 'FontSize', 12);

            % execution status and completed stages
            status = uigridlayout(layout, [1 3], 'Padding', [0 0 0 0], ...
                'ColumnWidth', {14, '1x', 160}, 'BackgroundColor', [1 1 1], 'ColumnSpacing', 6);
            app.StatusIndicator = uilamp(status, 'Color', [0.16 0.45 0.27]);
            app.StatusLabel = uilabel(status, 'Text', 'Ready', 'FontWeight', 'bold', ...
                'FontColor', [0.16 0.45 0.27]);
            app.StageLabel = uilabel(status, 'Text', 'No Stages Started', ...
                'HorizontalAlignment', 'right', 'FontColor', app.MutedColor);
            app.ProgressBar = uigridlayout(layout, [1 2], 'ColumnWidth', {1, '1x'}, ...
                'Padding', [0 5 0 5], 'ColumnSpacing', 0, 'BackgroundColor', [1 1 1]);
            uilabel(app.ProgressBar, 'Text', '', 'BackgroundColor', app.AccentColor);
            uilabel(app.ProgressBar, 'Text', '', 'BackgroundColor', [0.89 0.92 0.94]);

            % run, stop and close buttons
            buttons = uigridlayout(layout, [1 3], 'Padding', [0 0 0 0], ...
                'ColumnWidth', {'1x', '1x', '1x'}, 'BackgroundColor', [1 1 1]);
            app.RunAppButton = uibutton(buttons, 'Text', 'Run', 'FontWeight', 'bold', 'Enable', 'off', ...
                'Icon', fullfile(app.IconPath, 'run.svg'), ...
                'Interruptible', 'on', ...
                'BackgroundColor', [0.16 0.45 0.27], 'FontColor', [1 1 1], ...
                'ButtonPushedFcn', @(~, ~) app.runApplication());
            app.StopAppButton = uibutton(buttons, 'Text', 'Stop', 'FontWeight', 'bold', 'Enable', 'off', ...
                'Icon', fullfile(app.IconPath, 'stop.svg'), ...
                'BusyAction', 'queue', ...
                'BackgroundColor', [0.72 0.29 0.28], 'FontColor', [1 1 1], ...
                'ButtonPushedFcn', @(~, ~) app.stopApplication());
            app.CloseAppButton = uibutton(buttons, 'Text', 'Close', 'FontWeight', 'bold', ...
                'Icon', fullfile(app.IconPath, 'closewhite.svg'), ...
                'BackgroundColor', app.AccentColor, 'FontColor', [1 1 1], ...
                'ButtonPushedFcn', @(~, ~) app.closeApplication());

            app.refreshAudio();
            app.updateSelection();
            app.UIFigure.AutoResizeChildren = 'off';
            app.UIFigure.SizeChangedFcn = @(src, ~) app.resizeWindow(src, minimum);
        end
    end

    methods (Access = public)
        % constructor for the gui class
        function app = gui
            try
                createComponents(app);
                app.UIFigure.Visible = 'on';
            catch ME
                delete(app);
                rethrow(ME);
            end
        end

        % destructor for the gui class
        function delete(app)
            if ~isempty(app.UIFigure) && isvalid(app.UIFigure)
                delete(app.UIFigure);
            end
        end
    end
end
