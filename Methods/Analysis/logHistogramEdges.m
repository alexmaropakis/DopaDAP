function edges = logHistogramEdges(values, options)
% logHistogramEdges  Equal-width bins in log10, spanning whole decades of the
% data itself.
%
% Interval distributions are read on a log axis: it stretches the sub-second
% range where the motor bursts live and compresses the long pauses, which is
% what makes the two modes show as two peaks instead of one spike against the
% y axis. Bins must be equal-width in log space for that shape to mean
% anything, so they are placed per decade.
%
% The range comes from the data, so the same function bins seconds and
% milliseconds without being told which it was given.

arguments
    values double
    options.binsPerDecade double = 15
    options.lowPercentile double = 1
end

limits = decadeLimits(values, options.lowPercentile);
decades = log10(limits(2)) - log10(limits(1));
edges = logspace(log10(limits(1)), log10(limits(2)), options.binsPerDecade * decades + 1);

end
