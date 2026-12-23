function result = compareIntervals(x, y, options)
% compareIntervals  Wilcoxon test between two samples of intervals, plus the
% numbers a panel labels the comparison with.
%
% Nonparametric by choice: these distributions are strongly right-skewed and
% span decades, so a t-test on raw seconds tests the wrong thing. The effect is
% reported as the RATIO of medians, which is the scale-free way to say "15%
% faster" about an interval.
%
% Paired runs signrank on the event-by-event pairs (pre against post for the
% same press); unpaired runs ranksum (condition a against condition b). Needs
% the Statistics Toolbox for those two functions.
%
% A sample too small to test reports p = NaN rather than a number, so an
% underpowered panel says so instead of implying a result.
%
% OUTPUT result
%   .p .n .test .medianX .medianY .ratio .stars .label

arguments
    x double
    y double
    options.paired logical = false
end

x = x(:); y = y(:);
if options.paired
    ok = ~isnan(x) & ~isnan(y);
    x = x(ok); y = y(ok);
else
    x = x(~isnan(x)); y = y(~isnan(y));
end

result = struct('p', NaN, 'n', [numel(x), numel(y)], 'test', '', 'medianX', NaN, ...
    'medianY', NaN, 'ratio', NaN, 'stars', '', 'label', 'n too small to test');
if isempty(x) || isempty(y)
    return
end
result.medianX = median(x);
result.medianY = median(y);
result.ratio   = result.medianY / result.medianX;

if options.paired
    result.test = 'signed-rank';
    if numel(x) >= 6
        result.p = signrank(x, y);
    end
else
    result.test = 'rank-sum';
    if numel(x) >= 4 && numel(y) >= 4
        result.p = ranksum(x, y);
    end
end

if ~isnan(result.p)
    [text, result.stars] = formatPValue(result.p);
    result.label = sprintf('p = %s %s', text, result.stars);
end

end
