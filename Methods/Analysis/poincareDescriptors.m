function [t_min, sd1, sd2, whole] = poincareDescriptors(values, time_min, adjacent, tEnd_min, options)
% poincareDescriptors  SD1 and SD2 of a return plot, in a window slid across
% the session.
%
% A return plot collapses time: it shows how one value relates to the next, but
% not when. SD1 and SD2 summarise that shape, so recomputing them window by
% window puts the time axis back without a separate plot per window.
%
%   SD1  spread perpendicular to the diagonal -- how much the value changes
%        from one event to the very next. Small SD1 is a steady rhythm.
%   SD2  spread along the diagonal -- how much it drifts over the longer run.
%        Small SD2 means the animal held one pace.
%
% Both are computed on log10 values, matching the axes these are plotted on: in
% raw seconds a couple of minute-long pauses would set the scale.
%
% Both come from poincarePair, which holds the arithmetic and the reason only
% genuinely consecutive pairs enter the correlation. poincareLagProfile is the
% companion that sweeps the delay instead of the time.
%
% INPUTS
%   values, time_min - the series and when each value happened
%   adjacent         - whether each value's successor in the series is also
%                      its successor in time
%   tEnd_min         - session length, so windows cover the whole of it
%
% OPTIONS
%   window_min - width of the sliding window
%   minPairs   - a window with fewer pairs reports NaN rather than a number
%                resting on three points
%
% OUTPUTS
%   t_min, sd1, sd2 - the windowed series (NaN where a window was too empty)
%   whole           - .sd1 .sd2 .ratio over the whole session

arguments
    values double
    time_min double
    adjacent logical
    tEnd_min double
    options.window_min double = 5
    options.minPairs double = 10
end

positive  = values > 0;
logValues = log10(values(positive));
time_min  = time_min(positive);
adjacent  = adjacent(positive) & [positive(2:end); false];

t_min = (0:options.window_min/5:tEnd_min)';
sd1 = nan(size(t_min));
sd2 = nan(size(t_min));

for i = 1:numel(t_min)
    inWindow = time_min >= t_min(i) - options.window_min/2 & ...
               time_min <  t_min(i) + options.window_min/2;
    if sum(inWindow) >= options.minPairs + 1
        [sd1(i), sd2(i)] = poincarePair(logValues, adjacent & inWindow, 1, inWindow);
    end
end

[whole.sd1, whole.sd2] = poincarePair(logValues, adjacent);
whole.ratio = whole.sd1 / whole.sd2;

end
