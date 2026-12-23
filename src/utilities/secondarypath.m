function [Sw, Shw, Shx] = secondarypath(Pw, wn, L)
% Estimate secondary path coefficients using LMS
Sw = Pw*0.9;          % secondary path weights
yn = filter(Sw,1,wn); % desired signal
[~, ~, Shw, Shx] = lms(wn, yn, L, 0.1);
