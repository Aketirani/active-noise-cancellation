% temporary GUI cleanup regression
addpath(genpath('src'));
c = loadconfig();
assert(~isfield(c,'image2') && ~isfield(c,'image3'));
assert(~isfile(fullfile(c.image_path,'run.png')) && ~isfile(fullfile(c.image_path,'exit.png')));
expectedSim = readtable(fullfile(c.res_path,c.res1));
expectedOpt = readtable(fullfile(c.res_path,c.res2));
expectedSpeech = readtable(fullfile(c.res_path,c.res3));

% oversized and off-screen windows fit the desktop
w = windowstyle('Screen test',[3000 2000],[-10000 -10000]);
p = w.Position; m = get(groot,'MonitorPositions'); m=m(1,:);
assert(all(p(1:2)>=m(1:2)) && all(p(1:2)+p(3:4)<=m(1:2)+m(3:4)));
plotviewer(w,{}); assert(strcmp(findall(w,'Type','uilabel').Text,'No plots configured'));
assert(strcmp(findall(w,'Text','Previous').Enable,'off'));
close(w);

app=gui; fig=findall(groot,'Type','figure','Name','ANC GUI');
assert(isscalar(fig) && strcmp(fig.Visible,'on'));
runBtn=findall(fig,'Text','Run Application'); closeBtn=findall(fig,'Text','Close Application');
menuBar=findall(fig,'Text','Menu'); output=findall(fig,'Type','uitextarea');
labels={'Record audio','Simulate filters','Optimize parameters','Noise reduction'};
for i=1:numel(labels), modes(i)=findall(fig,'Text',labels{i}); end
assert(~contains(modes(1).Tooltip,'four seconds'));
invoke(runBtn); assert(any(contains(output.Value,'Select at least one mode.')));
drawnow; exportapp(fig,'validation/main.png');

% dialogs and plot navigation
for title={'Data','About'}
    menu=findall(fig,'Text',title{1}); menu.MenuSelectedFcn(menu,[]);
    win=findall(groot,'Type','figure','Name',title{1});
    assert(isscalar(win) && strcmp(win.Visible,'on'));
    invoke(findall(win,'Text','Close')); assert(~isvalid(win));
end
menu=findall(fig,'Text','Visuals'); menu.MenuSelectedFcn(menu,[]);
win=findall(groot,'Type','figure','Name','Visuals');
counter=findall(win,'Type','uilabel'); assert(strcmp(counter.Text,'1/6'));
invoke(findall(win,'Text','Previous')); assert(strcmp(counter.Text,'6/6'));
invoke(findall(win,'Text','Next')); assert(strcmp(counter.Text,'1/6'));
path=fullfile(c.plot_path,c.fig2); movefile(path,[path '.bak']);
restore=onCleanup(@() movefile([path '.bak'],path));
invoke(findall(win,'Text','Next')); assert(contains(counter.Text,'Plot unavailable'));
clear restore
invoke(findall(win,'Text','Previous')); invoke(findall(win,'Text','Next'));
assert(strcmp(counter.Text,'2/6')); drawnow; exportapp(win,'validation/visuals.png');
invoke(findall(win,'Text','Close'));

% full default pipeline and busy controls checked during real execution
rng('default'); set(modes(2:4),'Value',true);
fig.UserData=false;
t=timer('ExecutionMode','fixedSpacing','Period',0.2,'TimerFcn',@(~,~) checkBusy(fig,menuBar,runBtn,closeBtn));
start(t); invoke(runBtn); stop(t); delete(t);
disp(output.Value);
assert(any(contains(output.Value,'Application completed successfully.')),strjoin(output.Value,newline));
assert(fig.UserData,'Controls were not observed disabled during execution');
assert(strcmp(menuBar.Enable,'on') && strcmp(runBtn.Enable,'on') && strcmp(closeBtn.Enable,'on'));
compareErrors(expectedSim,readtable(fullfile(c.res_path,c.res1)));
compareErrors(expectedSpeech,readtable(fullfile(c.res_path,c.res3)));
assert(isequaln(expectedOpt,readtable(fullfile(c.res_path,c.res2))));

% direct four-argument call still works
anc(false,false,false,false);
% individual non-audio modes
for i=2:4
    set(modes,'Value',false); modes(i).Value=true;
    first=numel(output.Value); invoke(runBtn);
    lines=output.Value(first+1:end);
    assert(any(contains(lines,'Application completed successfully.')),strjoin(lines,newline));
    assert(sum(contains(lines,'Running Simulate Adaptive Filters')|contains(lines,'Running Optimize Parameters')|contains(lines,'Running Noise Reduction'))==1);
end

% missing data error restores menu and buttons
set(modes,'Value',false); modes(4).Value=true;
path=fullfile(c.data_path,c.data1); movefile(path,[path '.bak']);
restore=onCleanup(@() movefile([path '.bak'],path));
invoke(runBtn); assert(any(contains(output.Value,'Error:')));
assert(strcmp(menuBar.Enable,'on') && strcmp(runBtn.Enable,'on') && strcmp(closeBtn.Enable,'on'));
clear restore
menu.MenuSelectedFcn(menu,[]); win=findall(groot,'Type','figure','Name','Visuals');
invoke(closeBtn); assert(~isvalid(fig) && ~isvalid(win));
app=gui; fig=findall(groot,'Type','figure','Name','ANC GUI'); close(fig); assert(~isvalid(fig));
fprintf('PASS: screen bounds, dynamic plot list, empty and missing plots, busy controls, full scientific regression, individual modes, direct-call compatibility and error recovery.\n');

function invoke(button)
    button.ButtonPushedFcn(button,[]); drawnow;
end

function checkBusy(fig,menu,runBtn,closeBtn)
    if strcmp(menu.Enable,'off') && strcmp(runBtn.Enable,'off') && strcmp(closeBtn.Enable,'off')
        fig.UserData=true;
    end
end

function compareErrors(expected,actual)
    assert(isequaln(expected.Method,actual.Method));
    assert(all(abs(expected.Error-actual.Error)<=1e-12*abs(expected.Error)));
end
