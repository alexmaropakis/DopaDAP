function [medians, splitAt] = distributionMedians(values, edges, options)
% distributionMedians  One median for a distribution with a single mode, two
% for one with two separable modes.
%
% A single median drawn across a bimodal distribution lands in the trough
% between the modes and describes neither of them, so where two modes are
% actually detected the data is split at the dip between them and each side
% gets its own median. Where they are not, one median is the honest summary.
%
% Bimodality is decided on how deep the dip is rather than on the mere presence
% of two peaks: the trough has to fall to below maxTroughHeight of the smaller
% peak, otherwise it is a dent in one mode and not a boundary between two.
%
% OUTPUTS
%   medians - one or two values
%   splitAt - where they were split (empty if there was one mode)

arguments
    values double
    edges double
    options.maxTroughHeight double = 0.75
end

splitAt = [];
medians = median(values);
if numel(values) < 20
    return
end

[modes, troughs, separation] = distributionModes(values, edges);
if numel(modes) < 2
    return
end

% With more than two modes, split at the dip that separates best.
[bestSeparation, k] = min(separation);
if bestSeparation > options.maxTroughHeight
    return
end

splitAt = troughs(k);
below = values <= splitAt;
if any(below) && any(~below)
    medians = [median(values(below)), median(values(~below))];
end

end
