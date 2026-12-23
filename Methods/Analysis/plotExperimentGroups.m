function fig = plotExperimentGroups(summary, groupVariable, heading, options)
% plotExperimentGroups  Every measure across the cohort, grouped by one stim
% variable: the whole stim setting, or power alone. Mean +/- SEM across
% sessions, one point per session (as in LeverPress_Group_v2). Stim settings
% are colored by their pulse duration; power levels share the measure's color.
%
% INPUTS
%   summary       - table from animalMetrics across the cohort
%   groupVariable - 'condition' or 'power_mW'
%   heading       - the figure title and file name, e.g. 'Stim Setting'
%
% OPTIONS
%   unit          - appended to numeric tick labels, e.g. 'mW'
%   excludeAnimal - an animal left out entirely, e.g. the control
%   outputDir, save

arguments
    summary table
    groupVariable (1,:) char
    heading (1,:) char
    options.unit (1,:) char = ''
    options.excludeAnimal (1,:) char = ''
    options.outputDir (1,:) char = ''
    options.save logical = true
end

if ~isempty(options.excludeAnimal)
    summary = summary(~controlSplit(summary.animal, options.excludeAnimal), :);
end
definitions = animalMetricDefinitions();
palette = dopaPalette();

if strcmp(groupVariable, 'condition')
    levels = orderedConditions(summary);
    labels = cellstr(levels);
    inLevel = @(k) summary.condition == levels(k);
    colors = durationColor(arrayfun(@(k) summary.pulseDuration_ms(find(inLevel(k), 1)), 1:numel(levels)));
else
    levels = unique(summary.(groupVariable)(~isnan(summary.(groupVariable))));
    labels = arrayfun(@(v) strtrim(sprintf('%g %s', v, options.unit)), levels, 'UniformOutput', false);
    inLevel = @(k) summary.(groupVariable) == levels(k);
    colors = [];
end

% Panels widen with the number of groups so tick labels never overlap.
[fig, axes] = gridFigure(sprintf('By %s', heading), numel(definitions), ...
    max(300, 55 * numel(levels)), 300, bottom=iif(numel(levels) > 4, 170, 110));
for d = 1:numel(definitions)
    field = definitions(d).field;
    values = arrayfun(@(k) summary.(field)(inLevel(k)), 1:numel(levels), 'UniformOutput', false);
    panelColors = colors;
    if isempty(panelColors)
        panelColors = repmat(palette.(definitions(d).color).dark, numel(levels), 1);
    end
    barScatter(axes(d), values, panelColors, labels);
    if numel(levels) > 4
        xtickangle(axes(d), 45);
    end
    ylabel(axes(d), definitions(d).ylabel);
    title(axes(d), definitions(d).label);
end

if options.save
    saveFigure(fig, options.outputDir, ['Experiment_By' strrep(heading, ' ', '')]);
end
end

function out = iif(condition, a, b)
if condition, out = a; else, out = b; end
end
