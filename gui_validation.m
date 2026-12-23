% temporary GUI validation
addpath(genpath('src'));
c = loadconfig();
expectedSim = readtable(fullfile(c.res_path,c.res1));
expectedOpt = readtable(fullfile(c.res_path,c.res2));
expectedSpeech = readtable(fullfile(c.res_path,c.res3));
app = gui;
fig = findall(groot,'Type','figure','Name','ANC GUI');
assert(isscalar(fig) && strcmp(fig.Visible,'on'),'GUI did not initialize');
runBtn = findall(fig,'Text','Run Application');
closeBtn = findall(fig,'Text','Close Application');
output = findall(fig,'Type','uitextarea');
labels = {'Record audio','Simulate filters','Optimize parameters','Noise reduction'};
for i=1:numel(labels)
    modes(i) = findall(fig,'Text',labels{i});
end
assert(numel(modes)==4 && isscalar(output));
drawnow; pause(1);
capture(fig,'validation/main-after.png');

% no mode
invoke(runBtn);
assert(any(contains(output.Value,'Select at least one mode')));
assert(strcmp(runBtn.Enable,'on'));

% existing data and about dialogs
for title = {'Data','About'}
    menu = findall(fig,'Text',title{1});
    menu.MenuSelectedFcn(menu,[]);
    win = findall(groot,'Type','figure','Name',title{1});
    assert(isscalar(win) && ~isempty(findall(win,'Type','uitextarea')));
    drawnow;
    capture(win,['validation/' lower(title{1}) '.png']);
    invoke(findall(win,'Text','Close'));
    assert(~isvalid(win));
end

% plot navigation and missing-file handling
menu = findall(fig,'Text','Visuals');
menu.MenuSelectedFcn(menu,[]);
win = findall(groot,'Type','figure','Name','Visuals');
assert(isscalar(win));
counter = findall(win,'Type','uilabel');
assert(strcmp(counter.Text,'1/6'));
invoke(findall(win,'Text','Previous'));
assert(strcmp(counter.Text,'6/6'));
invoke(findall(win,'Text','Next'));
assert(strcmp(counter.Text,'1/6'));
plot = fullfile(c.plot_path,c.fig2);
movefile(plot,[plot '.bak']);
restore = onCleanup(@() movefile([plot '.bak'],plot));
invoke(findall(win,'Text','Next'));
assert(contains(counter.Text,'Plot unavailable'));
clear restore
invoke(findall(win,'Text','Previous'));
invoke(findall(win,'Text','Next'));
assert(strcmp(counter.Text,'2/6'));
drawnow; capture(win,'validation/visuals.png');
invoke(findall(win,'Text','Close'));

% full default pipeline through the actual GUI callback
rng('default');
set(modes(2:4),'Value',true);
invoke(runBtn);
disp(output.Value);
capture(fig,'validation/main-completed.png');
assert(any(contains(output.Value,'Application completed successfully.')), strjoin(output.Value,newline));
assert(any(contains(output.Value,'Running Simulate Adaptive Filters')));
assert(any(contains(output.Value,'Running Optimize Parameters')));
assert(any(contains(output.Value,'Running Noise Reduction')));
assert(strcmp(runBtn.Enable,'on') && strcmp(closeBtn.Enable,'on'));
compareErrors(expectedSim,readtable(fullfile(c.res_path,c.res1)));
compareErrors(expectedSpeech,readtable(fullfile(c.res_path,c.res3)));
assert(isequaln(expectedOpt,readtable(fullfile(c.res_path,c.res2))));
capture(fig,'validation/main-completed.png');

% individual non-audio modes, checking that the other stages do not run
for i=2:4
    set(modes,'Value',false); modes(i).Value=true;
    before = numel(output.Value);
    invoke(runBtn);
    lines = output.Value(before+1:end);
    assert(any(contains(lines,'Application completed successfully.')), strjoin(lines,newline));
    assert(sum(contains(lines,'Running Simulate Adaptive Filters') | contains(lines,'Running Optimize Parameters') | contains(lines,'Running Noise Reduction'))==1);
end

% missing data error restores controls
set(modes,'Value',false); modes(4).Value=true;
data = fullfile(c.data_path,c.data1);
movefile(data,[data '.bak']);
restore = onCleanup(@() movefile([data '.bak'],data));
invoke(runBtn);
assert(any(contains(output.Value,'Error:')));
assert(strcmp(runBtn.Enable,'on') && strcmp(closeBtn.Enable,'on'));
clear restore

% close via button and via window close request
menu = findall(fig,'Text','Visuals'); menu.MenuSelectedFcn(menu,[]);
win = findall(groot,'Type','figure','Name','Visuals');
invoke(closeBtn);
assert(~isvalid(fig) && ~isvalid(win));
app = gui; fig = findall(groot,'Type','figure','Name','ANC GUI');
close(fig); assert(~isvalid(fig));
fprintf('PASS: GUI creation, mode selection, dialog layout, plot navigation, missing files, full pipeline, individual modes, error recovery and closing.\n');

function invoke(button)
    assert(isscalar(button));
    button.ButtonPushedFcn(button,[]);
    drawnow;
end

function compareErrors(expected, actual)
    assert(isequaln(expected.Method,actual.Method));
    assert(all(abs(expected.Error-actual.Error)<=1e-12*abs(expected.Error)));
end

function capture(fig,path)
    try
        drawnow; pause(0.5); exportapp(fig,path);
    catch ME
        fprintf('Screenshot unavailable: %s\n',ME.message);
    end
end
