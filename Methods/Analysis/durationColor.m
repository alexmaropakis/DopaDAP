function colors = durationColor(duration_ms)
% durationColor  One fixed color per laser pulse duration, so a duration is the
% same color in every figure: 10 ms light blue, 100 ms pink, 500 ms green,
% 1000 ms purple (the first three as in LeverPress_Group_v2), anything else grey.
% Returns one RGB row per duration.

known  = [10; 100; 500; 1000];
colors = [0.40 0.75 1.00; 0.95 0.20 0.60; 0.30 0.75 0.40; 0.60 0.45 0.80];
grey   = [0.55 0.55 0.58];

[found, where] = ismember(duration_ms(:), known);
out = repmat(grey, numel(duration_ms), 1);
out(found, :) = colors(where(found), :);
colors = out;
end
