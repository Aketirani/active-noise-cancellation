function [y, e] = applyfilter(method, x, d, L, adaptation, mode, general, Sw, Shw, checkpoint)
% Evaluate one of the seven filters using the selected mode's settings.
% The secondary path estimate is supplied by the experiment, not the filter.
if startsWith(method, 'Fx') && any(~isfinite(Shw))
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
end
