function [y, e] = applyfilter(method, x, d, L, adaptation, mode, general, Sw, Shw, checkpoint)
% Evaluates the selected adaptive or Wiener filter.
%
% Inputs:
%   method     : [char] filter name (Wiener, LMS, NLMS, RLS or Fx variants)
%   x          : [Nx1] reference signal x(n)
%   d          : [Nx1] desired signal d(n)
%   L          : [1x1] filter length (positive integer)
%   adaptation : [1x1] step size or forgetting factor (NaN for Wiener)
%   mode       : [struct] parameters for the selected experiment
%   general    : [struct] general parameters
%   Sw         : [Px1] secondary path coefficients
%   Shw        : [Lx1] estimated secondary path (unused by ordinary filters)
%   checkpoint : [function handle] cancellation callback
%
% Outputs:
%   y : [Nx1] filter output y(n) or secondary path output y'(n)
%   e : [Nx1] squared error e(n)^2
%
% The secondary path estimate is supplied by the experiment.

if startsWith(method, 'Fx') && (isempty(Shw) || any(~isfinite(Shw)))
    y = nan(size(d));
    e = y;
    return
end
switch method
    case 'Wiener'
        [y, e] = wiener(x, d, L);
    case 'LMS'
        [y, e] = lms(x, d, L, adaptation, checkpoint);
    case 'NLMS'
        [y, e] = nlms(x, d, L, adaptation, mode.nlms_regularization, checkpoint);
    case 'RLS'
        [y, e] = rls(x, d, L, adaptation, general.rls_regularization, checkpoint);
    case 'FxLMS'
        [y, e] = fxlms(x, d, L, adaptation, Sw, Shw, checkpoint);
    case 'FxNLMS'
        [y, e] = fxnlms(x, d, L, adaptation, Sw, Shw, mode.nlms_regularization, checkpoint);
    case 'FxRLS'
        [y, e] = fxrls(x, d, L, adaptation, general.rls_regularization, Sw, Shw, checkpoint);
end
% Treat divergent outputs consistently with the browser implementation.
if any(~isfinite(y) | abs(y) > general.max_filter_output) || any(~isfinite(e))
    y = nan(size(d));
    e = y;
end
end
