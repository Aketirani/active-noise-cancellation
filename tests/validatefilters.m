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
check(fxlms(x,d,L,mu,I,I,z),lms(x,d,L,mu),'FxLMS identity');
check(fxnlms(x,d,L,mu,I,I,z,delta),nlms(x,d,L,mu,delta),'FxNLMS identity');
check(fxrls(x,d,L,beta,lambda,I,I,z),rls(x,d,L,beta,lambda),'FxRLS identity');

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
            [y,e] = fxlms(x,d,L,mu,S,Sh,z);
        case 'FxNLMS'
            [y,e] = fxnlms(x,d,L,mu,S,Sh,z,delta);
        case 'FxRLS'
            [y,e] = fxrls(x,d,L,beta,lambda,S,Sh,z);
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
check(fxlms(x,d,L,mu),zeros(size(x)),'FxLMS omitted path');
reject(@() nlms(x,d,L,2,delta));
reject(@() fxnlms(x,d,L,2,S,Sh,z,delta));
p = parameters(); p.optimization.alg = 'NLMS'; p.optimization.mu_vec = [0.1 2];
reject(@() parameters(p));

% Independent mode and algorithm settings, including legacy migration.
p = parameters();
assert(p.simulation.filters.NLMS == 0.5 && p.noise.filters.NLMS == 0.05);
assert(p.simulation.filters.FxLMS == 0.1 && p.noise.filters.FxLMS == 0.35);
p.simulation.filters.NLMS = 0.2;
p.simulation.lengths.NLMS = 12;
p.noise.filters.RLS = 0.98;
p.noise.L = 16;
p.noise.intensity = 75;
p.simulation.T = 12;
p.simulation.N = 3;
p.optimization.T = 300;
p.optimization.N = 5;
p = parameters(p);
assert(p.simulation.filters.NLMS == 0.2 && p.noise.filters.NLMS == 0.05);
assert(p.noise.filters.RLS == 0.98 && p.simulation.filters.RLS == 0.997);
assert(p.simulation.lengths.NLMS == 12 && p.simulation.lengths.LMS == 10);
assert(p.noise.L == 16 && p.noise.intensity == 75);
assert(p.optimization.T == 300 && p.optimization.N == 5 && p.simulation.N == 3);
old = struct('d', 4, 'p', 0, 'T', 2000, 'N', 200, 'L', 14, ...
    'L_vec', [10 12 14 16], 'mu_vec', [0.01 0.1], 'alg', 'LMS', 'play', 'none');
legacy = parameters(old);
assert(isequal(legacy.optimization.beta_vec, [0.99, 0.995, 0.997, 0.998, 0.999]));
assert(legacy.simulation.lengths.W == 14 && legacy.noise.L == 14);
assert(isequal(legacy.simulation.filters, filterparameters('simulation')));
assert(isequal(legacy.noise.filters, filterparameters('noise')));
bad = p; bad.optimization.alg = 'RLS'; bad.optimization.beta_vec = [0.997, 1]; reject(@() parameters(bad));
bad = p; bad.simulation.lengths.LMS = 13; reject(@() parameters(bad));
bad = p; bad.optimization.T = 10; reject(@() parameters(bad));
inactive = parameters(); inactive.optimization.alg = 'W';
inactive.optimization.mu_vec = NaN; inactive.optimization.beta_vec = NaN;
parameters(inactive, true);
strict = parameters(); strict.simulation.N = 1000; strict.optimization.N = 201;
parameters(strict, true);
strict.optimization.N = 1001; reject(@() parameters(strict, true));
strict = parameters(); strict.simulation.N = 1001; reject(@() parameters(strict, true));
strict = parameters(); strict.simulation.lengths.LMS = 8;
parameters(strict); reject(@() parameters(strict, true));
strict = parameters(); strict.noise.L = 11;
parameters(strict); reject(@() parameters(strict, true));
strict = parameters(); strict.optimization.alg = 'FxRLS'; strict.optimization.L_vec = [4 10];
parameters(strict); reject(@() parameters(strict, true));
reject(@() filterparameters('simulation', struct('NLMS', 2)));
reject(@() filterparameters('noise', struct('RLS', 1)));
reject(@() filterparameters('simulation', struct('LMS', 0)));
reject(@() filterparameters('noise', struct('Wiener', 0.1)));

% Check the settings actually reach both analysis functions.
folder = tempname;
mkdir(folder);
cleanup = onCleanup(@() rmdir(folder, 's'));
c = struct('res_path', folder, 'plot_path', folder, 'res1', 'sim.csv', ...
    'res2', 'opt.csv', 'fig3', 'opt.png', 'res3', 'noise.csv', 'fig1', 'sim1.png', 'fig2', 'sim2.png', ...
    'fig4', 'noise1.png', 'fig5', 'noise2.png', 'fig6', 'noise3.png', 'fs', 8000);
checkpoint = @() [];
progress = @(~) [];
path = [0.3; -0.2; 0.1];
rng(12, 'twister');
a = simulation(300, 3, 4, path, c, checkpoint, progress);
cfg = filterparameters('simulation', struct('NLMS', 0.2));
rng(12, 'twister');
b = simulation(300, 3, 4, path, c, checkpoint, progress, cfg);
assert(a.MSE(3) ~= b.MSE(3));
check(a.MSE([1 2 4:7]), b.MSE([1 2 4:7]), 'Independent simulation parameter');
for k = 1:7
    lengths = repmat(4, 1, 7);
    lengths(k) = 2;
    rng(12, 'twister');
    alternate = simulation(300, 3, lengths, path, c, checkpoint, progress);
    assert(a.MSE(k) ~= alternate.MSE(k));
    rest = setdiff(1:7, k);
    check(a.MSE(rest), alternate.MSE(rest), 'Independent simulation filter length');
end
assert(isequal(a.('Filter Length'), repmat(4,7,1)));
assert(a{2,'Step Size'} == 0.05 && a{4,'Forgetting Factor'} == 0.997);
rng(12, 'twister');
unstable = simulation(300, 3, 4, path, c, checkpoint, progress, struct('LMS', 1e6));
assert(isnan(unstable.MSE(2)) && strcmp(unstable.Error{2}, 'Unstable'));
check(a.MSE([1 3:7]), unstable.MSE([1 3:7]), 'Unstable algorithm isolation');
speech = sin((1:1000)'/10);
noise = 0.1*x(1:1000);
rng(12, 'twister');
a = noisyspeech(speech, noise, 4, path, c, 'none', checkpoint, progress);
cfg = filterparameters('noise', struct('RLS', 0.98));
rng(12, 'twister');
b = noisyspeech(speech, noise, 4, path, c, 'none', checkpoint, progress, cfg);
assert(a.MSE(4) ~= b.MSE(4));
check(a.MSE([1:3 5:7]), b.MSE([1:3 5:7]), 'Independent noise parameter');
lengths = [4 6 4 4 4 6 4];
rng(12, 'twister');
b = noisyspeech(speech, noise, lengths, path, c, 'none', checkpoint, progress);
assert(isequal(b.('Filter Length'), lengths(:)));
assert(all(a.MSE([2 6]) ~= b.MSE([2 6])));
check(a.MSE([1 3 4 5 7]), b.MSE([1 3 4 5 7]), 'Independent noise lengths');
defaults = parameters();
cfg = loadparameterconfig();
assert(defaults.general.sample_rate == cfg.general.sample_rate);
assert(isequal(defaults.optimization.grids.FxRLS.beta_vec, cfg.optimization.fxrls_forgetting_factors));
paths = loadconfig();
assert(strcmp(paths.data1, 'speech.mat') && strcmp(paths.data5, 'rec.mat'));
assert(strcmp(paths.fig1, 'SimulationPerformance.png'));
assert(strcmp(paths.res3, 'NoisySpeechErrors.csv'));
assert(strcmp(paths.time_zone, cfg.general.time_zone));
disp('Shared configuration format and path mapping: passed');

for method = {'RLS', 'FxRLS'}
    rng(12, 'twister');
    factors = [0.995, 0.997, 0.999];
    [length, step, factor] = optpara(300, 3, [4, 6], [], path, method{1}, c, checkpoint, progress, factors);
    assert(ismember(length, [4, 6]) && isnan(step) && ismember(factor, factors));
    result = readtable(fullfile(c.res_path, c.res2), 'VariableNamingRule', 'preserve');
    assert(height(result) == 6 && nnz(result.Best) == 1);
    winner = result(logical(result.Best),:);
    assert(winner.('Forgetting Factor') == factor && isnan(winner.('Step Size')));
    reject(@() optpara(300, 3, 4, [], path, method{1}, c, checkpoint, progress, [0.997, 1]));
end

% The legacy optional forgetting factor argument and fair grid order.
rng(12, 'twister');
[~, ~, factor] = optpara(300, 2, 4, [], path, 'RLS', c, checkpoint, progress);
defaults = parameters();
assert(ismember(factor, defaults.optimization.beta_vec));
rng(12, 'twister');
optpara(300, 3, [4 6], [0.03 0.05], path, 'LMS', c, checkpoint, progress);
first = readtable(fullfile(c.res_path,c.res2), 'VariableNamingRule','preserve');
rng(12, 'twister');
optpara(300, 3, [6 4], [0.05 0.03], path, 'LMS', c, checkpoint, progress);
second = readtable(fullfile(c.res_path,c.res2), 'VariableNamingRule','preserve');
first = sortrows(first, {'Filter Length','Step Size'});
second = sortrows(second, {'Filter Length','Step Size'});
check(first.MSE, second.MSE, 'Optimization candidate order independence');

% Execute the complete pipeline with and without simulation and compare
% subsequent results and caller RNG state.
c.data_path = folder;
c.log_path = folder;
c.log1 = 'validation_'; c.log2 = 'ddMMyyyy'; c.log3 = '.txt';
c.data1 = 'speech.mat'; c.data2 = 'noise.mat'; c.data3 = 'bpir.mat';
bpir = path;
save(fullfile(folder,c.data1), 'speech');
save(fullfile(folder,c.data2), 'noise');
save(fullfile(folder,c.data3), 'bpir');
p = parameters();
p.simulation.T = 200; p.simulation.N = 2;
p.optimization.T = 200; p.optimization.N = 2;
p.optimization.L_vec = [4 6]; p.optimization.mu_vec = [0.03 0.05];
p.noise.L = 4;
rng(42,'twister');
state = rng;
anc(false, false, true, true, progress, checkpoint, p, c);
assert(isequal(rng,state));
optBefore = readtable(fullfile(folder,c.res2),'VariableNamingRule','preserve');
noiseBefore = readtable(fullfile(folder,c.res3),'VariableNamingRule','preserve');
p.simulation.N = 3;
anc(false, true, true, true, progress, checkpoint, p, c);
assert(isequal(rng,state));
optAfter = readtable(fullfile(folder,c.res2),'VariableNamingRule','preserve');
noiseAfter = readtable(fullfile(folder,c.res3),'VariableNamingRule','preserve');
check(optBefore.MSE, optAfter.MSE, 'Optimization mode independence');
check(noiseBefore.MSE, noiseAfter.MSE, 'Noise reduction mode independence');

% Exercise the Results GUI formatter against each generated CSV and
% both missing parameters and unstable errors.
for file = {c.res1, c.res2, c.res3}
    original = readtable(fullfile(folder,file{1}), 'VariableNamingRule','preserve');
    formatted = formatresulttable(original);
    assert(height(formatted) == height(original));
    assert(iscellstr(formatted.MSE));
    assert(iscellstr(formatted.('Step Size')));
    assert(iscellstr(formatted.('Forgetting Factor')));
    assert(isnumeric(original.MSE));
end
fixture = table([1e-4; NaN], [0.05; NaN], [NaN; 0.997], {'', 'Unstable'}', ...
    'VariableNames', {'MSE', 'Step Size', 'Forgetting Factor', 'Error'});
formatted = formatresulttable(fixture);
assert(strcmp(formatted.MSE{2}, 'Unstable'));
assert(strcmp(formatted{2,'Step Size'}, {'—'}));
assert(strcmp(formatted{1,'Forgetting Factor'}, {'—'}));
assert(ismember('Error', formatted.Properties.VariableNames));
legacy = formatresulttable(table([1e-4; Inf], 'VariableNames', {'Error'}));
assert(strcmp(legacy.Error{2}, 'Unstable'));
disp('Results table formatting: passed');

% Results ordering uses the original doubles (not formatted strings).
% Ties preserve CSV order, and unstable candidates remain last in both directions.
raw = table({'Wiener'; 'LMS'; 'NLMS'; 'RLS'; 'FxLMS'; 'FxNLMS'; 'FxRLS'}, ...
    [1e-3; NaN; 1e-5; 1e-4; 1e-5; Inf; 2e-6], ...
    'VariableNames', {'Method', 'MSE'});
[ascending, ~, canOrder] = resulttableview(raw, 'ascend');
assert(canOrder && isequal(ascending.Method, raw.Method([7 3 5 4 1 2 6])));
descending = resulttableview(raw, 'descend');
assert(isequal(descending.Method, raw.Method([1 4 3 5 7 2 6])));
assert(isequaln(resulttableview(raw, 'default'), formatresulttable(raw)));
assert(isnumeric(raw.MSE));
raw.('Filter Length') = [12; 8; 10; 14; 10; 4; 16];
raw.('Step Size') = [NaN; .1; .5; NaN; .05; .01; NaN];
ordered = resulttableview(raw, 'ascend', 'Method');
assert(isequal(ordered.Method, {'FxLMS'; 'FxRLS'; 'NLMS'; 'RLS'; 'Wiener'; 'LMS'; 'FxNLMS'}));
ordered = resulttableview(raw, 'ascend', 'Filter Length');
assert(isequal(ordered.Method, raw.Method([3 5 1 4 7 2 6])));
ordered = resulttableview(raw, 'descend', 'Step Size');
assert(isequal(ordered.Method, raw.Method([3 5 1 2 4 6 7])));
disp('Results ordering and reset: passed');

% The optimum follows its source row through sorting, including ties,
% and cannot accidentally highlight an unstable candidate.
fixture = table([10; 12; 14; 16], [1e-4; 1e-5; 1e-5; NaN], [0; 0; 1; 0], ...
    'VariableNames', {'Filter Length', 'MSE', 'Best'});
[ordered, best] = resulttableview(fixture, 'ascend');
assert(isscalar(best) && ordered.('Filter Length')(best) == 14);
[ordered, best] = resulttableview(fixture, 'descend');
assert(isscalar(best) && ordered.('Filter Length')(best) == 14);
[ordered, best] = resulttableview(fixture, 'default');
assert(best == 3 && ordered.('Filter Length')(best) == 14);
fixture.Best = [0; 0; 0; 1];
[~, best] = resulttableview(fixture, 'ascend');
assert(isempty(best));
[~, ~, canOrder] = resulttableview(table(10, 'VariableNames', {'Filter Length'}), 'default');
assert(~canOrder);
disp('Optimization result highlighting: passed');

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
