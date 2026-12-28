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
p = parameters(); p.alg = 'NLMS'; p.mu_vec = [0.1 2];
reject(@() parameters(p));

% Mode-specific defaults, independent overrides, and invalid values.
p = parameters();
assert(p.simulation.NLMS == 0.5 && p.noise.NLMS == 0.05);
assert(p.simulation.FxLMS == 0.1 && p.noise.FxLMS == 0.35);
p.simulation.NLMS = 0.2;
p.noise.RLS = 0.98;
p = parameters(p);
assert(p.simulation.NLMS == 0.2 && p.noise.NLMS == 0.05);
assert(p.noise.RLS == 0.98 && p.simulation.RLS == 0.997);
legacy = parameters(rmfield(p, {'simulation', 'noise', 'beta_vec'}));
assert(isequal(legacy.beta_vec, [0.99, 0.995, 0.997, 0.998, 0.999]));
p.beta_vec = [0.997, 1];
reject(@() parameters(p));
assert(isequal(legacy.simulation, filterparameters('simulation')));
assert(isequal(legacy.noise, filterparameters('noise')));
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
assert(a.Error(3) ~= b.Error(3));
check(a.Error([1 2 4:7]), b.Error([1 2 4:7]), 'Independent simulation parameter');
speech = sin((1:1000)'/10);
noise = 0.1*x(1:1000);
rng(12, 'twister');
a = noisyspeech(speech, noise, 4, path, c, 'none', checkpoint, progress);
cfg = filterparameters('noise', struct('RLS', 0.98));
rng(12, 'twister');
b = noisyspeech(speech, noise, 4, path, c, 'none', checkpoint, progress, cfg);
assert(a.Error(4) ~= b.Error(4));
check(a.Error([1:3 5:7]), b.Error([1:3 5:7]), 'Independent noise parameter');

for method = {'RLS', 'FxRLS'}
    rng(12, 'twister');
    factors = [0.995, 0.997, 0.999];
    [length, step, factor] = optpara(300, 3, [4, 6], [], path, method{1}, c, checkpoint, progress, factors);
    assert(ismember(length, [4, 6]) && isnan(step) && ismember(factor, factors));
    result = readtable(fullfile(c.res_path, c.res2), 'VariableNamingRule', 'preserve');
    assert(result.('Forgetting Factor') == factor && isnan(result.('Step Size')));
    reject(@() optpara(300, 3, 4, [], path, method{1}, c, checkpoint, progress, [0.997, 1]));
end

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
