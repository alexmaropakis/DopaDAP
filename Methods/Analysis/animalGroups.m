function [levels, perAnimal, labels, animalsAt, sessionsAt] = animalGroups(summary, groupVariable, field)
% animalGroups  One number per ANIMAL at each level of a grouping variable.
%
% This is the unit every cohort comparison uses. Sessions from one mouse are
% not independent of each other, so pooling them would count the same animal
% several times and shrink the error bars around a sample size that was never
% there. Each animal is averaged within a level first and contributes one
% point; n is then the number of animals, which is what the statistics see.
%
% Levels come back ordered: stim conditions by dose through orderedConditions,
% anything numeric ascending.
%
% INPUTS
%   summary       - table from animalMetrics, across animals
%   groupVariable - the column to group on, e.g. 'condition' or 'power_mW'
%   field         - the metric, e.g. 'pressRate' (the _mean column is used)
%
% OUTPUTS
%   levels    - the ordered levels
%   perAnimal - cell array, perAnimal{k} is one value per animal at level k
%   labels    - display strings for the levels
%   animalsAt - cell array, which animal each of those values came from, so a
%               caller can hold one of them out as a control
%   sessionsAt- struct array per level with .values and .animal: every session
%               behind those means. An animal with seven sessions and one with
%               two are both a single point, so a panel that shows only the
%               means hides how much each one rests on.

arguments
    summary table
    groupVariable (1,:) char
    field (1,:) char
end

values = summary.([field '_mean']);
group  = summary.(groupVariable);

if strcmp(groupVariable, 'condition')
    levels = orderedConditions(summary);
    labels = cellstr(levels);
else
    levels = unique(group(~isnan(group)));
    labels = arrayfun(@(v) sprintf('%g', v), levels, 'UniformOutput', false);
end

animals = unique(summary.animal);
perAnimal = cell(numel(levels), 1);
animalsAt = cell(numel(levels), 1);
sessionsAt = struct('values', cell(numel(levels), 1), 'animal', cell(numel(levels), 1));
for k = 1:numel(levels)
    atLevel = group == levels(k);
    rowsHere = atLevel & ~isnan(values);
    sessionsAt(k).values = values(rowsHere);
    sessionsAt(k).animal = summary.animal(rowsHere);
    means = nan(numel(animals), 1);
    for a = 1:numel(animals)
        rows = atLevel & summary.animal == animals(a) & ~isnan(values);
        if any(rows)
            means(a) = mean(values(rows));
        end
    end
    present = ~isnan(means);
    perAnimal{k} = means(present);
    animalsAt{k} = animals(present);
end

end
