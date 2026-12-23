function limits = decadeLimits(values, lowPercentile)
% decadeLimits  Whole decades either side of the data, so a log axis gets clean
% ticks. The bottom comes from a low percentile rather than the single smallest
% point: one 1 ms re-press would otherwise drag the axis down four decades and
% flatten everything real into a band.

arguments
    values double
    lowPercentile double = 2
end

values = sort(values(values > 0));
if isempty(values)
    limits = [0.1 1];
    return
end

low = values(max(1, min(numel(values), ceil(lowPercentile/100 * numel(values)))));
limits = [10^floor(log10(low)), 10^ceil(log10(values(end)))];

end
