classdef gui < matlab.apps.AppBase
% Graphical user interface for the active noise cancellation experiments.
%
% Usage:
%   app = gui
%
% Outputs:
%   app : [gui object] application instance
%
% Loads the configuration, manages independent experiment settings, runs
% selected modes and displays execution logs, results and plots.

    properties (Access = private)
        UIFigure          matlab.ui.Figure
        ModeSelected      logical = false(1, 4)
        ModeButtons       matlab.ui.control.Button
        RunAppButton      matlab.ui.control.Button
        StopAppButton     matlab.ui.control.Button
        CloseAppButton    matlab.ui.control.Button
        ClearLogButton    matlab.ui.control.Button
        NavigationButtons matlab.ui.control.Button
        StatusLabel       matlab.ui.control.Label
        ElapsedLabel      matlab.ui.control.Label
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
        function content = createPage(app, title)
            % Creates a resource page and hides the main screen.
            %
            % Inputs:
            %   app   : [gui object] application instance
            %   title : [char] page title
            %
            % Outputs:
            %   content : [panel handle] container for the page contents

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

        % Display independent settings in the same three tabs as the Results page.
        function showParameters(app)
            page = app.createPage('Parameters');
            layout = uigridlayout(page, [3 1], 'RowHeight', {'1x', 20, 32}, ...
                'Padding', [0 0 0 0], 'RowSpacing', 4, 'BackgroundColor', [1 1 1]);
            tabs = uitabgroup(layout);
            message = uilabel(layout, 'Text', 'Changes take effect when you click Apply.', ...
                'FontColor', app.MutedColor, 'HorizontalAlignment', 'center');
            fields = struct();
            modes = {'simulation', 'optimization', 'noise_reduction'};
            titles = {'Simulate Filters', 'Optimize Parameters', 'Noise Reduction'};
            for i = 1:3
                mode = modes{i};
                tab = uitab(tabs, 'Title', titles{i}, 'Tag', mode);
                if i == 3
                    panel = uigridlayout(tab, [5 1], 'RowHeight', {64, 236, 28, 32, '1x'}, ...
                        'Padding', [12 10 12 10], 'RowSpacing', 4, 'BackgroundColor', app.SectionColor);
                    general = uigridlayout(panel, [2 4], 'RowHeight', {30, 30}, ...
                        'Padding', [0 0 0 0], 'RowSpacing', 4, 'ColumnSpacing', 8, ...
                        'BackgroundColor', app.SectionColor);
                    fields = app.addParameter(fields, general, 'noise_reduction__speech_sample', 'Speech Sample', 1, 1, message);
                    fields = app.addParameter(fields, general, 'noise_reduction__noise_intensity', 'Noise Intensity (%)', 1, 3, message);
                    fields = app.addParameter(fields, general, 'noise_reduction__audio_playback', 'Playback Signal', 2, 1, message);
                    fields = app.filterGrid(fields, panel, mode, message);
                    header = uigridlayout(panel, [1 4], 'ColumnWidth', {'1x', '1x', '1x', '1x'}, ...
                        'Padding', [0 0 0 0], 'ColumnSpacing', 8, 'BackgroundColor', app.SectionColor);
                    app.parameterLabel(header, 'Record Audio', 1, 1, true);
                    recordButtons = uigridlayout(header, [1 2], 'ColumnWidth', {'1x', '1x'}, ...
                        'Padding', [0 0 0 0], 'ColumnSpacing', 4, 'BackgroundColor', app.SectionColor);
                    recordButtons.Layout.Column = 4;
                    recordReset = uibutton(recordButtons, 'Text', 'Reset', 'FontColor', app.AccentColor);
                    recordApply = uibutton(recordButtons, 'Text', 'Apply', 'FontColor', app.AccentColor);
                    recording = uigridlayout(panel, [1 4], 'Padding', [0 0 0 0], ...
                        'ColumnSpacing', 8, 'BackgroundColor', app.SectionColor);
                    fields = app.addParameter(fields, recording, 'general__recording_duration', 'Recording Duration (s)', 1, 1, message);
                    fields = app.addParameter(fields, recording, 'general__play_recording', 'Play Recording', 1, 3, message);
                else
                    panel = uigridlayout(tab, [3 1], 'RowHeight', {32, 268, '1x'}, ...
                        'Padding', [12 10 12 10], 'RowSpacing', 8, 'BackgroundColor', app.SectionColor);
                    general = uigridlayout(panel, [1 2*(i+1)], ...
                        'Padding', [0 0 0 0], 'ColumnSpacing', 6, 'BackgroundColor', app.SectionColor);
                    col = 1;
                    if i == 2
                        fields = app.addParameter(fields, general, 'optimization__algorithm', 'Algorithm', 1, col, message);
                        col = 3;
                    end
                    fields = app.addParameter(fields, general, [mode '__iterations'], 'Iterations', 1, col, message);
                    fields = app.addParameter(fields, general, [mode '__experiments'], 'Experiments', 1, col+2, message);
                    fields = app.filterGrid(fields, panel, mode, message);
                end
            end
            recordReset.ButtonPushedFcn = @(~, ~) app.restoreParameters(fields, message, 'general');
            recordApply.ButtonPushedFcn = @(~, ~) app.applyParameters(fields, message, 'general');
            buttons = uigridlayout(layout, [1 2], 'ColumnWidth', {'1x', '1x'}, ...
                'Padding', [0 0 0 0], 'BackgroundColor', [1 1 1]);
            uibutton(buttons, 'Text', 'Reset', 'FontColor', app.AccentColor, ...
                'BackgroundColor', [0.96 0.97 0.98], ...
                'ButtonPushedFcn', @(~, ~) app.restoreParameters(fields, message, tabs.SelectedTab.Tag));
            uibutton(buttons, 'Text', 'Apply', 'FontColor', app.AccentColor, ...
                'BackgroundColor', [0.96 0.97 0.98], ...
                'ButtonPushedFcn', @(~, ~) app.applyParameters(fields, message, tabs.SelectedTab.Tag));
        end

        function fields = filterGrid(app, fields, panel, mode, message)
            % Creates the filter parameter controls for the selected mode.
            %
            % Inputs:
            %   app     : [gui object] application instance
            %   fields  : [struct] existing parameter control handles
            %   panel   : [container handle] parent layout
            %   mode    : [char] experiment section name
            %   message : [label handle] parameter status message
            %
            % Outputs:
            %   fields : [struct] updated parameter control handles

            optimizing = strcmp(mode, 'optimization');
            rowHeight = 30;
            headers = {'Algorithm', 'Filter Length', 'Step Size', 'Forgetting Factor'};
            widths = {'1x', '1x', '1x', '1x'};
            suffix = '';
            if optimizing
                headers = {'Algorithm', 'Filter Lengths', 'Step Sizes / Forgetting Factors'};
                widths = {82, '1x', '2x'};
                suffix = 's';
            elseif strcmp(mode, 'noise_reduction')
                rowHeight = 26;
            end
            grid = uigridlayout(panel, [8 numel(headers)], 'RowHeight', repmat({rowHeight},1,8), ...
                'ColumnWidth', widths, 'Padding', [0 0 0 0], ...
                'RowSpacing', 4, 'ColumnSpacing', 8, 'BackgroundColor', app.SectionColor);
            for j = 1:numel(headers), app.parameterLabel(grid, headers{j}, 1, j, true); end
            methods = {'Wiener', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'};
            for i = 1:numel(methods)
                method = methods{i};
                key = [mode '__' lower(method)];
                app.parameterLabel(grid, method, i+1, 1, true);
                fields = app.addParameter(fields, grid, [key '_filter_length' suffix], '', i+1, 2, message);
                for j = 3:numel(headers)
                    factor = endsWith(method, 'RLS');
                    step = endsWith(method, 'LMS');
                    if factor && (optimizing || j == 4)
                        fields = app.addParameter(fields, grid, [key '_forgetting_factor' suffix], '', i+1, j, message);
                    elseif step && j == 3
                        fields = app.addParameter(fields, grid, [key '_step_size' suffix], '', i+1, j, message);
                    else
                        app.parameterLabel(grid, '—', i+1, j, false);
                    end
                end
            end
        end

        function parameterLabel(app, parent, text, row, column, emphasis)
            label = uilabel(parent, 'Text', text, 'FontSize', 12, 'FontColor', app.TextColor);
            label.Layout.Row = row;
            label.Layout.Column = column;
            if emphasis, label.FontWeight = 'bold'; end
            if strcmp(text, '—'), label.HorizontalAlignment = 'center'; end
        end

        function fields = addParameter(app, fields, form, key, label, row, column, message)
            % Adds a parameter control using its configuration value and limits.
            %
            % Inputs:
            %   app     : [gui object] application instance
            %   fields  : [struct] existing parameter control handles
            %   form    : [grid layout handle] parent layout
            %   key     : [char] section and parameter key
            %   label   : [char] field label
            %   row     : [1x1] layout row
            %   column  : [1x1] layout column
            %   message : [label handle] parameter status message
            %
            % Outputs:
            %   fields : [struct] updated parameter control handles

            if ~isempty(label)
                app.parameterLabel(form, label, row, column, true);
                column = column + 1;
            end
            parts = strsplit(key, '__');
            mode = parts{1};
            name = parts{2};
            value = app.Parameters.(mode).(name);
            switch name
                case 'speech_sample'
                    field = uidropdown(form, 'Items', {'Female Voice', 'Male Voice'}, 'ItemsData', {'speech', 'rec'});
                case 'play_recording'
                    field = uidropdown(form, 'Items', {'Off', 'On'}, 'ItemsData', [0 1]);
                case 'algorithm'
                    field = uidropdown(form, 'Items', {'Wiener', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'});
                case 'audio_playback'
                    field = uidropdown(form, 'Items', {'None', 'Speech', 'Noise', 'Noisy Speech', ...
                        'Ideal Noise-Free', 'Wiener', 'LMS', 'NLMS', 'RLS', 'FxLMS', 'FxNLMS', 'FxRLS'}, ...
                        'ItemsData', {'none', 's', 'fx', 'd', 'dfx', 'wiener', 'lms', 'nlms', 'rls', 'fxlms', 'fxnlms', 'fxrls'});
                otherwise
                    if strcmp(mode, 'optimization') && endsWith(name, {'_lengths','_sizes','_factors'})
                        field = uieditfield(form, 'text');
                        value = app.listText(value);
                    else
                        field = uieditfield(form, 'numeric', 'Value', value);
                        [limits, integral, increment] = app.parameterLimits(app.Parameters, mode, name);
                        field.Limits = limits;
                        if integral, field.RoundFractionalValues = 'on'; end
                        if increment > 0 && limits(1) == 0
                            field.LowerLimitInclusive = 'off';
                            if isfinite(limits(2)), field.UpperLimitInclusive = 'off'; end
                        end
                    end
            end
            field.Value = value;
            field.Layout.Row = row;
            field.Layout.Column = column;
            field.ValueChangedFcn = @(~, ~) set(message, 'Text', 'Changes not applied.');
            fields.(key) = field;
        end

        function [limits, integral, increment] = parameterLimits(~, p, mode, name)
            % Returns the configured limits and increments for a parameter.
            %
            % Inputs:
            %   p    : [struct] application parameters
            %   mode : [char] parameter section name
            %   name : [char] parameter name
            %
            % Outputs:
            %   limits    : [1x2] minimum and maximum permitted values
            %   integral  : [1x1 logical] whether the parameter must be an integer
            %   increment : [1x1] configured increment (0 if unrestricted)

            g = p.general;
            n = p.noise_reduction;
            integral = false;
            increment = 0;
            limits = [-Inf Inf];
            if strcmp(name, 'iterations')
                limits = [g.min_iterations g.max_iterations]; integral = true;
            elseif strcmp(name, 'experiments')
                limits = [1 g.max_experiments]; integral = true;
            elseif contains(name, '_filter_length')
                minimum = g.min_filter_length;
                if ~strcmp(mode, 'noise_reduction') && startsWith(name, 'fx')
                    minimum = g.filtered_analysis_min_length;
                end
                limits = [minimum g.max_filter_length]; integral = true;
                if strcmp(mode, 'noise_reduction'), increment = n.filter_length_increment; end
            elseif strcmp(name, 'noise_intensity')
                limits = [n.min_noise_intensity n.max_noise_intensity];
                increment = n.noise_intensity_increment; integral = true;
            elseif contains(name, '_step_size')
                limits = [0 Inf];
                if contains(name, 'nlms'), limits(2) = 2; end
                increment = g.step_size_increment;
                if strcmp(mode, 'noise_reduction')
                    limits = [n.min_step_size n.max_step_size];
                    if startsWith(name,'fxlms'), limits(2) = n.fxlms_max_step_size; end
                end
            elseif contains(name, '_forgetting_factor')
                limits = [0 1];
                increment = g.forgetting_factor_increment;
                if strcmp(mode, 'noise_reduction')
                    limits = [n.min_forgetting_factor n.max_forgetting_factor];
                    if startsWith(name,'fxrls'), limits(1) = n.fxrls_min_forgetting_factor; end
                end
            elseif strcmp(name, 'recording_duration')
                limits = [0 Inf];
            end
        end

        function text = listText(~, value)
            text = strjoin(cellstr(string(compose('%g', value(:)))), ', ');
        end

        function restoreParameters(app, fields, message, mode)
            defaults = loadconfig('parameters.txt');
            for key = fieldnames(fields)'
                parts = strsplit(key{1}, '__');
                if ~strcmp(parts{1}, mode), continue; end
                value = defaults.(mode).(parts{2});
                if isa(fields.(key{1}), 'matlab.ui.control.EditField')
                    value = app.listText(value);
                end
                fields.(key{1}).Value = value;
            end
            message.Text = 'Defaults restored. Click Apply to use them.';
        end

        function applyParameters(app, fields, message, mode)
            try
                values = app.Parameters;
                for key = fieldnames(fields)'
                    parts = strsplit(key{1}, '__');
                    if ~strcmp(parts{1}, mode), continue; end
                    field = fields.(key{1});
                    value = field.Value;
                    if isa(field, 'matlab.ui.control.EditField')
                        list = regexprep(strtrim(value), '^\[(.*)\]$', '$1');
                        tokens = regexp(strtrim(list), '\s*,\s*|\s+', 'split');
                        value = str2double(tokens);
                    end
                    values.(parts{1}).(parts{2}) = value;
                end
                app.validateSettings(values);
                app.Parameters = values;
                message.Text = 'Selected mode applied.';
            catch ME
                message.Text = 'Parameters not applied.';
                uialert(app.UIFigure, ME.message, 'Invalid Parameters', 'Icon', 'error');
            end
        end

        function validateSettings(app, p)
            assert(any(strcmp(p.optimization.algorithm, {'Wiener','LMS','NLMS','RLS','FxLMS','FxNLMS','FxRLS'})), 'Invalid optimization algorithm.');
            assert(any(strcmp(p.noise_reduction.speech_sample, {'speech','rec'})), 'Invalid speech sample.');
            assert(any(strcmp(p.noise_reduction.audio_playback, {'none','s','fx','d','dfx','wiener','lms','nlms','rls','fxlms','fxnlms','fxrls'})), 'Invalid playback signal.');
            validateattributes(p.general.sample_rate, {'numeric'}, {'scalar','integer','positive'});
            validateattributes(p.general.secondary_path_scale, {'numeric'}, {'scalar','real','finite','nonzero'});
            validateattributes(p.general.secondary_path_step_size, {'numeric'}, {'scalar','positive','finite'});
            validateattributes(p.general.rls_regularization, {'numeric'}, {'scalar','positive','finite'});
            for mode = {'simulation','optimization','noise_reduction'}
                validateattributes(p.(mode{1}).nlms_regularization, {'numeric'}, {'scalar','positive','finite'});
            end
            assert(isscalar(p.general.play_recording) && ismember(p.general.play_recording, [0 1]), 'Play recording must be 0 or 1.');
            for mode = {'simulation','optimization','noise_reduction','general'}
                section = p.(mode{1});
                for key = fieldnames(section)'
                    name = key{1};
                    filterKey = ~isempty(regexp(name, '^(wiener|lms|nlms|rls|fxlms|fxnlms|fxrls)_(filter_lengths?|step_sizes?|forgetting_factors?)$', 'once'));
                    if ~filterKey && ~any(strcmp(name, {'iterations','experiments','noise_intensity','recording_duration'}))
                        continue
                    end
                    [limits, integral, increment] = app.parameterLimits(p, mode{1}, name);
                    v = section.(name);
                    label = strrep(name, '_', ' ');
                    assert(isnumeric(v) && isreal(v) && ~isempty(v) && all(isfinite(v)) && ...
                        all(v >= limits(1) & v <= limits(2)), '%s must be between %g and %g.', label, limits(1), limits(2));
                    if integral, assert(all(v == fix(v)), '%s must be an integer.', label); end
                    if limits(1) == 0
                        assert(all(v > 0 & v < limits(2)), '%s must be strictly within its limits.', label);
                    elseif increment > 0 && strcmp(mode{1}, 'noise_reduction')
                        ticks = (v-limits(1))/increment;
                        assert(all(abs(ticks-round(ticks)) < 1e-8), '%s must use increments of %g.', label, increment);
                    end
                    if strcmp(mode{1}, 'optimization') && endsWith(name, {'_lengths','_sizes','_factors'})
                        limit = p.general.max_parameter_candidates;
                        if endsWith(name,'_lengths'), limit = p.general.max_length_candidates; end
                        assert(numel(v) <= limit && numel(unique(v)) == numel(v), 'Invalid or duplicate %s candidates.', label);
                    else
                        assert(isscalar(v), '%s must be a single value.', label);
                    end
                end
            end
        end

        % Display saved plots in execution order.
        function showVisuals(app)
            plots = app.Config.plots;
            files = {plots.simulation_performance, plots.simulation_convergence, ...
                plots.optimization, plots.noise_performance, plots.noise_convergence, plots.noise_comparison};
            page = app.createPage('Plots');
            layout = uigridlayout(page, [3 1], 'RowHeight', {'1x', 24, 34}, ...
                'Padding', [15 15 15 15], 'BackgroundColor', [1 1 1]);
            image = uiimage(layout, 'ScaleMethod', 'fit');
            counter = uilabel(layout, 'HorizontalAlignment', 'center', 'FontColor', app.MutedColor);
            nav = uigridlayout(layout, [1 2], 'Padding', [0 0 0 0], 'BackgroundColor', [1 1 1]);
            uibutton(nav, 'Text', 'Previous', 'Icon', fullfile(app.IconPath, 'previous.svg'), ...
                'ButtonPushedFcn', @(~, ~) showImage(-1));
            uibutton(nav, 'Text', 'Next', 'Icon', fullfile(app.IconPath, 'next.svg'), ...
                'ButtonPushedFcn', @(~, ~) showImage(1));
            index = 1;
            showImage(0);

            function showImage(direction)
                index = mod(index-1+direction, numel(files))+1;
                file = fullfile(plots.path, files{index});
                if isfile(file)
                    image.ImageSource = file;
                    counter.Text = sprintf('Plot %d of %d | File Updated: %s', index, numel(files), app.fileTimestamp(file));
                else
                    image.ImageSource = '';
                    counter.Text = sprintf('Plot %d of %d - Unavailable', index, numel(files));
                end
            end
        end

        function text = fileTimestamp(app, file)
            info = dir(file);
            timestamp = datetime(info.datenum, 'ConvertFrom', 'datenum', ...
                'TimeZone', 'local', 'Format', 'dd-MMM-yyyy HH:mm:ss');
            text = char(timestamp);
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
                keys = {'simulation', 'optimization', 'noise_reduction'};
                file = fullfile(app.Config.results.path, app.Config.results.(keys{i}));
                if ~isfile(file)
                    uilabel(content, 'Text', 'No results available.', 'HorizontalAlignment', 'center');
                    continue
                end
                try
                    raw = readtable(file, 'VariableNamingRule', 'preserve');
                    header = uigridlayout(content, [1 2], 'ColumnWidth', {'1x', 100}, ...
                        'Padding', [0 0 0 0], 'ColumnSpacing', 6, 'BackgroundColor', [1 1 1]);
                    uilabel(header, 'Text', ['File Updated: ', app.fileTimestamp(file)], ...
                        'FontColor', app.MutedColor);
                    reset = uibutton(header, 'Text', 'Reset Order', 'FontColor', app.AccentColor, ...
                        'BackgroundColor', [0.96 0.97 0.98], 'Tooltip', 'Reset result order', ...
                        'UserData', struct('column', '', 'direction', 'default'));
                    data = resulttable(raw, 'default');
                    columns = data.Properties.VariableNames;
                    % Fixed matching widths keep the clickable headers aligned
                    % with the table; wide results scroll horizontally together.
                    widths = max(90, 8 * double(strlength(string(columns))) + 30);
                    body = uigridlayout(content, [2 1], 'RowHeight', {30, '1x'}, ...
                        'ColumnWidth', {sum(widths) + 22}, 'RowSpacing', 0, ...
                        'Padding', [0 0 0 0], 'BackgroundColor', [1 1 1], 'Scrollable', 'on');
                    heads = uigridlayout(body, [1 numel(columns)+1], ...
                        'ColumnWidth', [num2cell(widths), {20}], 'ColumnSpacing', 0, ...
                        'Padding', [1 0 1 0], 'BackgroundColor', [1 1 1]);
                    buttons = gobjects(1, numel(columns));
                    for j = 1:numel(columns)
                        buttons(j) = uibutton(heads, 'Text', [columns{j}, ' ↕'], ...
                            'FontWeight', 'bold', 'FontColor', app.TextColor, ...
                            'BackgroundColor', [0.96 0.97 0.98]);
                    end
                    tbl = uitable(body, 'Data', data, 'ColumnName', [], 'RowName', [], ...
                        'ColumnWidth', num2cell(widths), 'ColumnSortable', false);
                    for j = 1:numel(columns)
                        buttons(j).ButtonPushedFcn = @(~, ~) app.updateResultOrder(tbl, raw, reset, buttons, columns, columns{j});
                    end
                    reset.ButtonPushedFcn = @(~, ~) app.updateResultOrder(tbl, raw, reset, buttons, columns, '');
                    app.updateResultOrder(tbl, raw, reset, buttons, columns, '');
                catch ME
                    delete(content.Children);
                    uilabel(content, 'Text', ['Unable to read results: ', ME.message], 'WordWrap', 'on');
                end
            end
        end

        % Sort raw values, not formatted strings, and keep the optimum highlighted.
        function updateResultOrder(app, tbl, raw, reset, buttons, columns, column)
            previous = reset.UserData;
            if isempty(column)
                direction = 'default';
            elseif strcmp(previous.column, column) && strcmp(previous.direction, 'ascend')
                direction = 'descend';
            else
                direction = 'ascend';
            end
            [data, bestRows] = resulttable(raw, direction, column);
            if ~isempty(tbl.StyleConfigurations), removeStyle(tbl); end
            tbl.Data = data;
            tbl.ColumnName = [];
            if ~isempty(bestRows)
                style = uistyle('BackgroundColor', [0.898 0.957 0.929], ...
                    'FontColor', [0.16 0.45 0.27], 'FontWeight', 'bold');
                addStyle(tbl, style, 'row', bestRows(:).');
            end
            reset.UserData = struct('column', column, 'direction', direction);
            for j = 1:numel(columns)
                arrow = '↕';
                next = 'ascending';
                active = strcmp(column, columns{j});
                if active && strcmp(direction, 'ascend')
                    arrow = '↑';
                    next = 'descending';
                elseif active && strcmp(direction, 'descend')
                    arrow = '↓';
                end
                buttons(j).Text = [columns{j}, ' ', arrow];
                buttons(j).Tooltip = ['Sort ', columns{j}, ' ', next];
                if active
                    buttons(j).FontColor = app.AccentColor;
                    buttons(j).BackgroundColor = [0.84 0.90 0.96];
                else
                    buttons(j).FontColor = app.TextColor;
                    buttons(j).BackgroundColor = [0.96 0.97 0.98];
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
            app.setStatus('Running', app.AccentColor);
            app.RunStarted = tic;
            app.LastUpdate = -Inf;
            app.ElapsedLabel.Text = 'Elapsed: 00:00:00';
            runCleanup = onCleanup(@() app.setRunning(false));
            try
                app.setRunning(true);
                anc(modes, app.Parameters, app.Config, ...
                    @(message) app.reportProgress(message), @() app.checkStop());
                app.StopAppButton.Enable = 'off';
                app.setProgress(app.StageCount);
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
                app.StatusLabel.Text = ['Running: ', section{1}];
            elseif startsWith(message, 'Progress:')
                app.StatusLabel.Text = message;
            elseif startsWith(message, 'Saving ')
                app.StatusLabel.Text = erase(message, '...');
            end
            app.logMessage(message);
        end

        % update execution status
        function setStatus(app, message, color)
            app.StatusLabel.Text = message;
            app.StatusLabel.FontColor = color;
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
            screen = get(groot, 'ScreenSize');
            dimensions = min([760 650], screen(3:4)-[40 80]);
            position = max(screen(1:2)+[20 40], min([100 100], screen(1:2)+screen(3:4)-dimensions-[20 40]));
            app.UIFigure = uifigure('Name', 'ANC GUI', 'Position', [position dimensions], ...
                'Color', [1 1 1], 'Resize', 'on', 'Visible', 'off');
            theme(app.UIFigure, 'light');
            app.UIFigure.CloseRequestFcn = @(~, ~) app.closeApplication();
            app.Config = loadconfig('config.txt');
            app.Parameters = loadconfig('parameters.txt');
            app.validateSettings(app.Parameters);
            app.IconPath = fullfile(app.Config.images.path, 'icons');
            minimum = min([740 640], app.UIFigure.Position(3:4));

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
                header.ImageSource = fullfile(app.Config.images.path, app.Config.images.anc_diagram);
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
            navigation = uigridlayout(section, [1 3], 'Padding', [0 0 0 0], ...
                'ColumnWidth', {'1x', '1x', '1x'}, 'BackgroundColor', section.BackgroundColor);
            names = {'Parameters', 'Results', 'Plots'};
            menuIcons = {'parameters.svg', 'results.svg', 'plots.svg'};
            callbacks = {@(~, ~) app.showParameters(), ...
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
            status = uigridlayout(layout, [1 1], 'Padding', [0 0 0 0], ...
                'BackgroundColor', [1 1 1]);
            app.StatusLabel = uilabel(status, 'Text', 'Ready', 'FontWeight', 'bold', ...
                'FontColor', [0.16 0.45 0.27]);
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
        function app = gui
            % Constructs the application and loads the shared configuration.
            %
            % Outputs:
            %   app : [gui object] initialized application instance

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
