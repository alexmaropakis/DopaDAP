function [t_min, share] = windowedShare(time_min, flag, tEnd_min, window_min)
% windowedShare  The share of flagged events inside each window, in a window
% slid across the session.
%
% Windows with no events in them come back NaN rather than 0: no presses is not
% the same as no bursts, and plotting it as zero would invent a collapse the
% animal never had.

arguments
    time_min double
    flag logical
    tEnd_min double
    window_min double = 5
end

t_min = (0 : window_min/5 : tEnd_min)';
share = nan(size(t_min));

for i = 1:numel(t_min)
    inWindow = time_min >= t_min(i) - window_min/2 & time_min < t_min(i) + window_min/2;
    if any(inWindow)
        share(i) = mean(flag(inWindow));
    end
end

end
