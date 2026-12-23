before=load('baseline/cleanup_snapshot.mat');
after=load('cleanup_snapshot.mat');
assert(isequal(before.state,after.state),'Random sequence changed');
for i=1:numel(before.curves)
    a=before.curves{i}; b=after.curves{i};
    assert(numel(a)==numel(b),'Plot line count changed');
    for j=1:numel(a)
        assert(isequal(size(a{j}),size(b{j})),'Curve size changed');
        assert(isequal(isfinite(a{j}),isfinite(b{j})),'Curve finiteness changed');
        ind=isfinite(a{j});
        d=abs(a{j}(ind)-b{j}(ind));
        assert(all(d<=1e-6*max(1,max(abs(a{j}(ind))))),'Curve values changed');
    end
end
c=loadconfig();
for file={c.res1,c.res3}
    a=readtable(fullfile('baseline','results',file{1}));
    b=readtable(fullfile(c.res_path,file{1}));
    assert(isequal(a.Method,b.Method));
    disp(file{1}); disp(table(a.Method,a.Error,b.Error,abs(a.Error-b.Error),'VariableNames',{'Method','Before','After','Difference'}));
    assert(all(abs(a.Error-b.Error)<=1e-8*max(abs(a.Error),eps)),'MSE changed');
end
a=readtable(fullfile('baseline','results',c.res2),'VariableNamingRule','preserve');
b=readtable(fullfile(c.res_path,c.res2),'VariableNamingRule','preserve');
assert(isequal(a,b),'Optimal parameters changed'); disp(b);
mkdir('validation'); copyfile(fullfile(c.plot_path,'*.png'),'validation'); copyfile(fullfile(c.res_path,'*.csv'),'validation');
disp('DEFAULT REGRESSION PASSED');
c.res_path=tempname; mkdir(c.res_path); c.plot_path=c.res_path;
x=randn(40,1)*0.1; y=filter([0.3;0.1],1,x);
Sw=[0.3;0.1]*0.9; [~,~,Shw,Shx]=lms(x,filter(Sw,1,x),3,0.1);
methods={@(x,y)wiener(x,y,3),@(x,y)lms(x,y,3,0.05),@(x,y)nlms(x,y,3,0.05,0.01),@(x,y)rls(x,y,3,0.997,0.1),@(x,y)fxlms(x,y,3,0.05,Sw,Shw,Shx),@(x,y)fxnlms(x,y,3,0.05,Sw,Shw,Shx,0.01),@(x,y)fxrls(x,y,3,0.997,0.1,Sw,Shw,Shx)};
for i=1:7
    f=methods{i};
    [u,v]=f(x,y); [ur,vr]=f(x',y'); assert(isequal(u,ur)&&isequal(v,vr));
    [u,v]=f(zeros(40,1),zeros(40,1)); assert(all(isfinite(u))&&all(isfinite(v)));
    mustfail(@()f([NaN;x(2:end)],y)); mustfail(@()f(x+1i,y)); mustfail(@()f(x(1:2),y(1:2)));
end
Te=simulation(1,2,1,0.3,c); assert(height(Te)==7&&all(isfinite(Te.Error)));
for i=1:2
    figure(i); lines=findobj(gca,'Type','line'); assert(numel(lines)==7&&all(arrayfun(@(l)numel(l.YData)==1,lines)));
end
close all; disp('SINGLE ITERATION PASSED');
algs={'W','LMS','NLMS','RLS','FxLMS','FxNLMS','FxRLS'};
for i=1:7
    [L,mu]=optpara(40,2,[2,3],[0.01,0.03],[0.3;0.1],algs{i},c);
    assert(ismember(L,[2,3]));
    if ismember(i,[1,4,7]), assert(isnan(mu)); else, assert(ismember(mu,[0.01,0.03])); end
    close all;
end
mustfail(@() optpara(10,1,11,0.1,1,'LMS',c));
mustfail(@() optpara(20,1,2,realmax,1,'LMS',c));
Te=noisyspeech(zeros(1,20),zeros(25,1),3,[0.3;0.1],c,'none'); assert(all(Te.Error==0)); close all;
file=tempname; fid=fopen(file,'w'); fprintf(fid,'a: 8\nb: true\nc: [1, 2; 3, 4]\nd: "100%% ready" %% Comment\n'); fclose(fid);
p=loadconfig(file); assert(p.a==8&&p.b&&isequal(p.c,[1,2;3,4])&&strcmp(p.d,'100% ready')); delete(file);
file=tempname; fid=fopen(file,'w'); fprintf(fid,'a: [1+2]\n'); fclose(fid); mustfail(@()loadconfig(file)); delete(file);
c=loadconfig(); log=fullfile(c.log_path,[c.log1,datestr(datetime('now'),c.log2),c.log3]); old=fileread(log);
anc(false,false,false,false); assert(startsWith(fileread(log),old));
disp('ALL EDGE CASES PASSED');
function mustfail(f)
    failed=false;
    try
        f();
    catch
        failed=true;
    end
    assert(failed,'Expected validation failure');
end
