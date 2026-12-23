function conditions = orderedConditions(summary)
% orderedConditions  The stim settings in numerical order -- power first, then
% pulse duration -- so bars climb the dose from left to right rather than
% appearing in whatever order the sessions happened to run.
%
% A session with no stim has nothing to sort on, so it goes first, where a
% baseline belongs.
%
% INPUT
%   summary - a table with .condition, .power_mW and .pulseDuration_ms, as
%             animalMetrics returns

arguments
    summary table
end

[~, firstRow] = unique(summary.condition, 'stable');
key = [summary.power_mW(firstRow), summary.pulseDuration_ms(firstRow)];
key(isnan(key)) = -Inf;
[~, order] = sortrows(key);
conditions = summary.condition(firstRow(order));

end
