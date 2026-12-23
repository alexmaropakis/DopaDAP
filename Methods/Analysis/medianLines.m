function text = medianLines(ax, medians, color)
% medianLines  A distribution's medians as dashed lines, unlabelled, with
% their values returned as a string for the legend.
%
% Up to four medians plus a threshold can share one panel, and five labels
% pinned to five lines land on top of each other however they are staggered --
% there are only three label rows to stagger them across. In the legend they
% cost nothing, and the shade of each line says which group it belongs to.
%
% INPUTS
%   ax, medians, color - the axes, one or two medians, the shade to draw in
%
% OUTPUT
%   text - the values, joined, for the caller's legend entry

arguments
    ax
    medians double
    color
end

medians = medians(~isnan(medians));
for i = 1:numel(medians)
    xline(ax, medians(i), '--', 'Color', color, 'LineWidth', 1.2, ...
        'HandleVisibility', 'off');
end

if isempty(medians)
    text = '--';
else
    text = strjoin(arrayfun(@(m) formatNumber(m, 2), medians, 'UniformOutput', false), ' and ');
end

end
