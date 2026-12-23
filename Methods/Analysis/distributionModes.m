function [modes, troughs, separation] = distributionModes(values, edges)
% distributionModes  The peaks of a distribution and the dips between them.
%
% Counts are smoothed before peaks are looked for: at the bin widths these
% figures use, raw counts are noisy enough to invent peaks that are not there.
% A peak also has to clear a tenth of the tallest one to count, which keeps
% ripples on the shoulder of a big mode -- and small artifact populations like
% the few-millisecond lever bounces -- from being called modes of their own.
%
% INPUTS
%   values - the data
%   edges  - the bin edges it is being drawn with, so the modes reported are
%            the modes the reader can actually see in the histogram
%
% OUTPUTS
%   modes      - peak positions, in the units of values
%   troughs    - the dip position between each neighbouring pair of modes
%   separation - for each trough, its height as a fraction of the smaller of
%                the two peaks it sits between. Near 0 means two clearly
%                separate modes; near 1 means a dent in one mode.

arguments
    values double
    edges double
end

modes = []; troughs = []; separation = [];
if numel(values) < 20
    return
end

if all(edges > 0)
    centers = sqrt(edges(1:end-1) .* edges(2:end)); % log-spaced bins
else
    centers = (edges(1:end-1) + edges(2:end)) / 2;
end

counts = conv(histcounts(values, edges), ones(1,5)/5, 'same');
[peakHeights, peakBins] = findpeaks(counts, 'MinPeakProminence', 0.10*max(counts));
if isempty(peakBins)
    return
end

modes = centers(peakBins);
troughs = zeros(1, numel(peakBins)-1);
separation = zeros(1, numel(peakBins)-1);
for k = 1:numel(peakBins)-1
    [dipHeight, dip] = min(counts(peakBins(k):peakBins(k+1)));
    troughs(k) = centers(peakBins(k) + dip - 1);
    separation(k) = dipHeight / min(peakHeights(k), peakHeights(k+1));
end

end
