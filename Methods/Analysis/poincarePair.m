function [sd1, sd2] = poincarePair(x, pairStart, lag, inSample)
% poincarePair  The two Poincare descriptors for one set of pairs, at one lag.
%
%   SD1 = s*sqrt(1 - r)     spread perpendicular to the diagonal
%   SD2 = s*sqrt(1 + r)     spread along it
%
% where s is the spread of every value in the sample and r the correlation
% between values `lag` apart. Taking s from the whole sample but r only from
% the pairs flagged in pairStart is the point: dropping the inter-bout gaps
% closes the series up, and a pair straddling a dropped gap is a transition
% the animal never made.
%
% INPUTS
%   x         - the values, already in whatever space they are measured in
%               (log10 here, matching the axes these are plotted on)
%   pairStart - true where x(i) and x(i+lag) are genuinely lag apart
%   lag       - how many events ahead the partner sits
%   inSample  - which values the spread is taken over (default: all)

arguments
    x double
    pairStart logical
    lag double = 1
    inSample logical = true(size(x))
end

sd1 = NaN; sd2 = NaN;
spread = std(x(inSample));
pairs = find(pairStart);
if numel(pairs) < 3 || spread == 0
    return
end

correlation = corrcoef(x(pairs), x(pairs + lag));
correlation = correlation(1,2);
if isnan(correlation)
    return
end

sd1 = spread * sqrt(max(1 - correlation, 0));
sd2 = spread * sqrt(max(1 + correlation, 0));

end
