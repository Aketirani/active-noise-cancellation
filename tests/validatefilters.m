function validatefilters
% Quick checks for the seven filters, shared settings and result tables.
% Run from the repository root: addpath('tests'); validatefilters
addpath(genpath(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'src')));
state = rng;
restore = onCleanup(@() rng(state));
rng(12, 'twister');

% Small, deterministic system identification problem.
p = loadconfig('parameters.txt');
c = loadconfig('config.txt');
assert(isfile(fullfile(c.data.path, c.data.speech)));
assert(isfile(fullfile(c.data.path, c.data.primary_path)));
assert(isfield(p.simulation,'nlms_step_size') && isfield(p.noise_reduction,'nlms_step_size'));
methods = {'Wiener','LMS','NLMS','RLS','FxLMS','FxNLMS','FxRLS'};
assert(any(strcmp(p.optimization.algorithm,methods)));
assert(any(strcmp(p.noise_reduction.selected_algorithm,methods)));
disp('Configuration: passed');

x = randn(600,1);
d = filter([0.3 -0.2 0.1],1,x);
L = 4;
I = [1; zeros(L-1,1)];
outputs = cell(1,7);
mode.nlms_regularization = 0.01;
mode.fxnlms_regularization = mode.nlms_regularization;
mode.rls_regularization = 0.1;
mode.fxrls_regularization = mode.rls_regularization;
general.max_filter_output = p.general.max_filter_output;
for k = 1:7
    name = methods{k};
    parameter = NaN;
    if endsWith(name,'LMS'), parameter = 0.05; end
    if endsWith(name,'RLS'), parameter = 0.997; end
    [y,e] = applyfilter(name,x,d,L,parameter,mode,general,I,I,@() []);
    assert(all(isfinite(y)) && norm(e-(d-y).^2,inf) < 1e-10, '%s: invalid output.',name);
    assert(mean(e(end-99:end)) < 0.1*mean(d(end-99:end).^2), '%s: did not converge.',name);
    outputs{k} = y;
end
for k = 2:4
    assert(norm(outputs{k}-outputs{k+3},inf) < 1e-9, '%s: identity path mismatch.',methods{k+3});
end
% Independent known LMS samples and Wiener least-squares solution.
assert(norm(lms([1;1;1],[1;1;1],1,0.5)-[0;0.5;0.75],inf) < 1e-10);
X = convmtx(x,L);
expected = filter(X\[d;zeros(L-1,1)],1,x);
assert(norm(outputs{1}-expected,inf) < 1e-9);
% A delayed secondary path exercises the actual Filtered-X updates.
S = [0;0.8;0.15];
delayed = filter(S,1,d);
for k = 5:7
    parameter = 0.05;
    if k == 7, parameter = 0.997; end
    [~,e] = applyfilter(methods{k},x,delayed,L,parameter,mode,general,S,[S;0],@() []);
    assert(all(isfinite(e)) && mean(e(end-99:end)) < 0.1*mean(delayed(end-99:end).^2), ...
        '%s: delayed path did not converge.',methods{k});
end
% Unstable outputs are rejected without changing the filter equations.
[unstable, ~] = applyfilter('LMS',x,d,L,100,mode,general,I,I,@() []);
assert(all(isnan(unstable)));
disp('Seven filters: passed');

% Check sorting, formatting and the optimized row without regenerating plots.
raw = table([10;12;14], [1e-4;1e-5;NaN], [false;true;false], ...
    'VariableNames',{'Filter Length','MSE','Best'});
[ordered,best] = resulttable(raw,'ascend');
assert(isequal(ordered.('Filter Length'),[12;10;14]));
assert(best == 1 && strcmp(ordered.MSE{3},'Unstable'));
[ordered,best] = resulttable(raw,'default');
assert(isequal(ordered.('Filter Length'),raw.('Filter Length')) && best == 2);
for file = {c.results.simulation,c.results.optimization,c.results.noise_reduction}
    original = readtable(fullfile(c.results.path,file{1}),'VariableNamingRule','preserve');
    assert(~ismember('Error', original.Properties.VariableNames));
    formatted = resulttable(original);
    assert(height(formatted) == height(original) && iscellstr(formatted.MSE));
end
disp('Results tables: passed');
disp('Quick validation passed.');
end
