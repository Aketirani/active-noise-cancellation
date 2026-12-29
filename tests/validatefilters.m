function validatefilters
% Independently validate the seven filters using deterministic synthetic signals.
% Run from the repository root: addpath('tests'); validatefilters

addpath(genpath(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'src')));
rng(12, 'twister');

L = 4;
mu = 0.05;
delta = 0.01;
beta = 0.997;
lambda = 0.1;
x = randn(3000,1);
d = filter([0.3 -0.2 0.1],1,x);
I = [1; zeros(L-1,1)];
z = zeros(L,1);

% Wiener: independent finite-record least-squares solution with zero padding
X = convmtx(x,L);
w = X\[d; zeros(L-1,1)];
[y,e] = wiener(x,d,L);
check(y,filter(w,1,x),'Wiener');
check(e,(d-y).^2,'Wiener squared error');

% RLS: independent exponentially weighted batch least squares
N = 100;
U = X(1:N,:);
yr = zeros(N,1);
for n = 2:N
    k = n-1;
    A = U(1:k,:).*sqrt(beta.^(k-(1:k)'));
    b = d(1:k).*sqrt(beta.^(k-(1:k)'));
    w = [A; sqrt(lambda*beta^k)*eye(L)]\[b; z];
    yr(n) = U(n,:)*w;
end
check(rls(x(1:N),d(1:N),L,beta,lambda),yr,'RLS batch solution');

% Filtered algorithms must reduce to their ordinary counterparts at S=1
check(fxlms(x,d,L,mu,I,I),lms(x,d,L,mu),'FxLMS identity');
check(fxnlms(x,d,L,mu,I,I,delta),nlms(x,d,L,mu,delta),'FxNLMS identity');
check(fxrls(x,d,L,beta,lambda,I,I),rls(x,d,L,beta,lambda),'FxRLS identity');

% Independent delayed secondary path and imperfect estimate
S = [0; 0.8; 0.15];
Sh = [0; 0.75; 0.12; 0];
d = filter(conv(S,[0.25; -0.1; 0.05]),1,x);
V = convmtx(filter(Sh,1,x),L);
for alg = {'FxLMS','FxNLMS','FxRLS'}
    % Independent oracle: precompute filtered regressors, solve RLS gain
    % from the correlation matrix rather than updating its inverse.
    w = z;
    R = lambda*eye(L);
    u = zeros(size(x));
    expected = u;
    for n = 1:numel(x)
        u(n) = X(n,:)*w;
        j = min(n,numel(S));
        expected(n) = S(1:j)'*u(n:-1:n-j+1);
        v = V(n,:)';
        e = d(n)-expected(n);
        switch alg{1}
            case 'FxLMS'
                w = w+mu*v*e;
            case 'FxNLMS'
                w = w+(mu/(delta+v'*v))*v*e;
            case 'FxRLS'
                R = beta*R+v*v';
                w = w+(R\v)*e;
        end
    end
    switch alg{1}
        case 'FxLMS'
            [y,e] = fxlms(x,d,L,mu,S,Sh);
        case 'FxNLMS'
            [y,e] = fxnlms(x,d,L,mu,S,Sh,delta);
        case 'FxRLS'
            [y,e] = fxrls(x,d,L,beta,lambda,S,Sh);
    end
    check(y,expected,alg{1});
    check(e,(d-y).^2,[alg{1}, ' squared error']);
    ratio = mean(e(end-199:end))/mean(d(end-199:end).^2);
    assert(ratio < 0.05,[alg{1}, ' did not converge with path mismatch.']);
    fprintf('%s delayed-path residual ratio: %.6g\n',alg{1},ratio);
end

% Ordinary system identification and degenerate reference
for y = {lms(x,d,L,mu), nlms(x,d,L,mu,delta), rls(x,d,L,beta,lambda)}
    assert(mean((d(end-199:end)-y{1}(end-199:end)).^2) < 0.05*mean(d(end-199:end).^2));
end
check(wiener(zeros(size(x)),d,L),zeros(size(x)),'Wiener singular correlation');
check(nlms(zeros(size(x)),d,L,mu,delta),zeros(size(x)),'NLMS zero reference');
reject(@() nlms(x,d,L,2,delta));
reject(@() fxnlms(x,d,L,2,S,Sh,delta));
% Both modes read their independent defaults directly from the shared file.
p = loadconfig('parameters.txt');
assert(p.simulation.nlms_step_size == 0.5 && p.noise_reduction.nlms_step_size == 0.05);
assert(p.simulation.fxlms_step_size == 0.1 && p.noise_reduction.fxlms_step_size == 0.35);
c = loadconfig('config.txt');
assert(strcmp(c.data.speech, 'speech.mat') && strcmp(c.data.example_recording, 'rec.mat'));
assert(strcmp(c.plots.simulation_performance, 'SimulationPerformance.png'));
assert(strcmp(c.results.noise_reduction, 'NoisySpeechErrors.csv'));
disp('Shared configuration: passed');

% Run each analysis with small synthetic signals and temporary output files.
folder = tempname;
mkdir(folder);
cleanup = onCleanup(@() rmdir(folder, 's'));
c.results.path = folder;
c.plots.path = folder;
c.logs.path = folder;
c.data.path = folder;
checkpoint = @() [];
progress = @(~) [];
path = [0.3; -0.2; 0.1];
methods = {'wiener','lms','nlms','rls','fxlms','fxnlms','fxrls'};
for method = methods
    key = [method{1} '_filter_length'];
    p.simulation.(key) = 4;
    p.noise_reduction.(key) = 4;
end
p.simulation.iterations = 300;
p.simulation.experiments = 3;
p.optimization.iterations = 300;
p.optimization.experiments = 3;
rng(12, 'twister');
a = simulation(path, c, p, checkpoint, progress);
cfg = p;
cfg.simulation.nlms_step_size = 0.2;
rng(12, 'twister');
b = simulation(path, c, cfg, checkpoint, progress);
assert(a.MSE(3) ~= b.MSE(3));
check(a.MSE([1 2 4:7]), b.MSE([1 2 4:7]), 'Independent simulation parameter');
for k = 1:7
    cfg = p;
    cfg.simulation.([methods{k} '_filter_length']) = 2;
    rng(12, 'twister');
    alternate = simulation(path, c, cfg, checkpoint, progress);
    assert(a.MSE(k) ~= alternate.MSE(k));
    rest = setdiff(1:7, k);
    check(a.MSE(rest), alternate.MSE(rest), 'Independent simulation filter length');
end
assert(isequal(a.('Filter Length'), repmat(4,7,1)));
assert(a{2,'Step Size'} == 0.05 && a{4,'Forgetting Factor'} == 0.997);
cfg = p;
cfg.simulation.lms_step_size = 1e6;
rng(12, 'twister');
unstable = simulation(path, c, cfg, checkpoint, progress);
assert(isnan(unstable.MSE(2)) && strcmp(unstable.Error{2}, 'Unstable'));
check(a.MSE([1 3:7]), unstable.MSE([1 3:7]), 'Unstable algorithm isolation');

speech = sin((1:1000)'/10);
noise = 0.1*x(1:1000);
rng(12, 'twister');
a = noisyspeech(speech, noise, path, c, p, 'Synthetic', checkpoint, progress);
cfg = p;
cfg.noise_reduction.rls_forgetting_factor = 0.98;
rng(12, 'twister');
b = noisyspeech(speech, noise, path, c, cfg, 'Synthetic', checkpoint, progress);
assert(a.MSE(4) ~= b.MSE(4));
check(a.MSE([1:3 5:7]), b.MSE([1:3 5:7]), 'Independent noise parameter');
cfg = p;
cfg.noise_reduction.lms_filter_length = 6;
cfg.noise_reduction.fxnlms_filter_length = 6;
rng(12, 'twister');
b = noisyspeech(speech, noise, path, c, cfg, 'Synthetic', checkpoint, progress);
assert(isequal(b.('Filter Length'), [4;6;4;4;4;6;4]));
assert(all(a.MSE([2 6]) ~= b.MSE([2 6])));
check(a.MSE([1 3 4 5 7]), b.MSE([1 3 4 5 7]), 'Independent noise lengths');

% All seven optimization modes: lengths, step sizes and forgetting factors.
for method = {'Wiener','LMS','NLMS','RLS','FxLMS','FxNLMS','FxRLS'}
    cfg = p;
    cfg.optimization.algorithm = method{1};
    key = lower(method{1});
    cfg.optimization.([key '_filter_lengths']) = [4 6];
    if endsWith(key, 'lms')
        cfg.optimization.([key '_step_sizes']) = [0.03 0.05];
    elseif endsWith(key, 'rls')
        cfg.optimization.([key '_forgetting_factors']) = [0.995 0.999];
    end
    rng(12, 'twister');
    [L, step, factor] = optpara(path, c, cfg, checkpoint, progress);
    assert(ismember(L, [4 6]));
    result = readtable(fullfile(c.results.path, c.results.optimization), 'VariableNamingRule', 'preserve');
    assert(nnz(result.Best) == 1);
    winner = result(logical(result.Best),:);
    assert(winner.('Filter Length') == L);
    if endsWith(key, 'lms')
        assert(height(result) == 4 && ismember(step, [0.03 0.05]) && isnan(factor));
        assert(winner.('Step Size') == step);
    elseif endsWith(key, 'rls')
        assert(height(result) == 4 && ismember(factor, [0.995 0.999]) && isnan(step));
        assert(winner.('Forgetting Factor') == factor);
    else
        assert(height(result) == 2 && isnan(step) && isnan(factor));
    end
end
disp('All seven optimization algorithms: passed');

cfg = p;
cfg.optimization.algorithm = 'LMS';
cfg.optimization.lms_filter_lengths = [4 6];
cfg.optimization.lms_step_sizes = [0.03 0.05];
rng(12, 'twister');
optpara(path, c, cfg, checkpoint, progress);
first = readtable(fullfile(c.results.path, c.results.optimization), 'VariableNamingRule','preserve');
cfg.optimization.lms_filter_lengths = [6 4];
cfg.optimization.lms_step_sizes = [0.05 0.03];
rng(12, 'twister');
optpara(path, c, cfg, checkpoint, progress);
second = readtable(fullfile(c.results.path, c.results.optimization), 'VariableNamingRule','preserve');
first = sortrows(first, {'Filter Length','Step Size'});
second = sortrows(second, {'Filter Length','Step Size'});
check(first.MSE, second.MSE, 'Optimization candidate order independence');

% Pipeline mode independence and preservation of caller RNG state.
bpir = path;
save(fullfile(folder,c.data.speech), 'speech');
save(fullfile(folder,c.data.noise), 'noise');
save(fullfile(folder,c.data.primary_path), 'bpir');
rng(42,'twister');
state = rng;
anc([false true true false], cfg, c, progress, checkpoint);
assert(isequal(rng,state));
optBefore = readtable(fullfile(folder,c.results.optimization),'VariableNamingRule','preserve');
noiseBefore = readtable(fullfile(folder,c.results.noise_reduction),'VariableNamingRule','preserve');
cfg.simulation.experiments = 2;
anc([true true true false], cfg, c, progress, checkpoint);
assert(isequal(rng,state));
optAfter = readtable(fullfile(folder,c.results.optimization),'VariableNamingRule','preserve');
noiseAfter = readtable(fullfile(folder,c.results.noise_reduction),'VariableNamingRule','preserve');
check(optBefore.MSE, optAfter.MSE, 'Optimization mode independence');
check(noiseBefore.MSE, noiseAfter.MSE, 'Noise reduction mode independence');

% Exercise the Results GUI formatter against each generated CSV and
% both missing parameters and unstable errors.
for file = {c.results.simulation, c.results.optimization, c.results.noise_reduction}
    original = readtable(fullfile(folder,file{1}), 'VariableNamingRule','preserve');
    formatted = resulttable(original);
    assert(height(formatted) == height(original));
    assert(iscellstr(formatted.MSE));
    assert(iscellstr(formatted.('Step Size')));
    assert(iscellstr(formatted.('Forgetting Factor')));
    assert(isnumeric(original.MSE));
end
fixture = table([1e-4; NaN], [0.05; NaN], [NaN; 0.997], {'', 'Unstable'}', ...
    'VariableNames', {'MSE', 'Step Size', 'Forgetting Factor', 'Error'});
formatted = resulttable(fixture);
assert(strcmp(formatted.MSE{2}, 'Unstable'));
assert(strcmp(formatted{2,'Step Size'}, {'—'}));
assert(strcmp(formatted{1,'Forgetting Factor'}, {'—'}));
assert(ismember('Error', formatted.Properties.VariableNames));
disp('Results table formatting: passed');

% Results ordering uses the original doubles (not formatted strings).
% Ties preserve CSV order, and unstable candidates remain last in both directions.
raw = table({'Wiener'; 'LMS'; 'NLMS'; 'RLS'; 'FxLMS'; 'FxNLMS'; 'FxRLS'}, ...
    [1e-3; NaN; 1e-5; 1e-4; 1e-5; Inf; 2e-6], ...
    'VariableNames', {'Method', 'MSE'});
ascending = resulttable(raw, 'ascend');
assert(isequal(ascending.Method, raw.Method([7 3 5 4 1 2 6])));
descending = resulttable(raw, 'descend');
assert(isequal(descending.Method, raw.Method([1 4 3 5 7 2 6])));
reset = resulttable(raw, 'default');
assert(isequal(reset.Method, raw.Method));
assert(isnumeric(raw.MSE));
raw.('Filter Length') = [12; 8; 10; 14; 10; 4; 16];
raw.('Step Size') = [NaN; .1; .5; NaN; .05; .01; NaN];
ordered = resulttable(raw, 'ascend', 'Method');
assert(isequal(ordered.Method, {'FxLMS'; 'FxRLS'; 'NLMS'; 'RLS'; 'Wiener'; 'LMS'; 'FxNLMS'}));
ordered = resulttable(raw, 'ascend', 'Filter Length');
assert(isequal(ordered.Method, raw.Method([3 5 1 4 7 2 6])));
ordered = resulttable(raw, 'descend', 'Step Size');
assert(isequal(ordered.Method, raw.Method([3 5 1 2 4 6 7])));
disp('Results ordering and reset: passed');

% The optimum follows its source row through sorting, including ties,
% and cannot accidentally highlight an unstable candidate.
fixture = table([10; 12; 14; 16], [1e-4; 1e-5; 1e-5; NaN], [0; 0; 1; 0], ...
    'VariableNames', {'Filter Length', 'MSE', 'Best'});
[ordered, best] = resulttable(fixture, 'ascend');
assert(isscalar(best) && ordered.('Filter Length')(best) == 14);
[ordered, best] = resulttable(fixture, 'descend');
assert(isscalar(best) && ordered.('Filter Length')(best) == 14);
[ordered, best] = resulttable(fixture, 'default');
assert(best == 3 && ordered.('Filter Length')(best) == 14);
fixture.Best = [0; 0; 0; 1];
[~, best] = resulttable(fixture, 'ascend');
assert(isempty(best));
disp('Optimization result highlighting: passed');

% Full default experiment against the previously published MATLAB values.
defaults = loadconfig('parameters.txt');
paths = loadconfig('config.txt');
reference = paths.results;
paths.results.path = folder;
paths.plots.path = folder;
paths.logs.path = folder;
anc([true true true false], defaults, paths, progress, checkpoint);
for file = {reference.simulation, reference.optimization, reference.noise_reduction}
    expected = readtable(fullfile(reference.path, file{1}), 'VariableNamingRule', 'preserve');
    actual = readtable(fullfile(folder, file{1}), 'VariableNamingRule', 'preserve');
    assert(height(actual) == height(expected));
    assert(all(abs(actual.MSE./expected.MSE - 1) < 1e-5), 'Published MSE changed: %s', file{1});
    if ismember('Best', expected.Properties.VariableNames)
        assert(isequal(actual.Best, expected.Best), 'Published optimum changed.');
    end
end
disp('Published MATLAB default results: passed');

disp('Independent filter validation passed.');
end

function check(actual,expected,name)
assert(norm(actual-expected,inf) <= 1e-9*max(1,norm(expected,inf)), ...
    '%s does not match the reference.',name);
fprintf('%s: passed\n',name);
end

function reject(test)
rejected = false;
try
    test();
catch
    rejected = true;
end
assert(rejected,'Invalid parameters were accepted.');
end
