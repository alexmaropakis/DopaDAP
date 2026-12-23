function [figs, days] = plotAnimal(sessions, options)
% plotAnimal  One animal across its sessions.
%
%   <animal>_AnimalProgression  every measure against session number, one dot
%                               per session, colored by laser pulse duration
%                               (marker shape by power when it varies)
%   <animal>_AnimalConditions   the same measures grouped by stim setting:
%                               mean +/- SEM across sessions, one point each
%
% Sessions are one animal's; loadSessionData groups them before calling this.
%
% OPTIONS
%   boutThreshold_s - interval cutoff for the measures (sessionBehavior)
%   outputDir       - defaults to the animal's folder
%   save            - write the figures to disk
%
% OUTPUTS
%   figs - [progression, conditions]
%   days - the table behind them, from animalMetrics

arguments
    sessions struct
    options.boutThreshold_s double = 2
    options.outputDir (1,:) char = ''
    options.save logical = true
end

definitions = animalMetricDefinitions();
days = animalMetrics(sessions, boutThreshold_s=options.boutThreshold_s);
animal = sessions(1).animal;
if height(days) < 2
    warning('plotAnimal: %s has only %d session(s) -- nothing to follow.', animal, height(days));
    figs = gobjects(1);
    return
end

outDir = options.outputDir;
if isempty(outDir)
    outDir = fileparts(sessions(1).path); % the animal's folder holds its sessions
end

figs = [progressionFigure(days, definitions, animal), conditionFigure(days, definitions, animal)];
if options.save
    saveFigure(figs(1), outDir, sprintf('%s_AnimalProgression', animal));
    saveFigure(figs(2), outDir, sprintf('%s_AnimalConditions', animal));
end
end

%% ------------------------------------------------------------------ figures

function fig = progressionFigure(days, definitions, animal)
[fig, axes] = gridFigure(animal, numel(definitions), 420, 300, legendRoom=200);
conditions = orderedConditions(days);
for d = 1:numel(definitions)
    handles = drawProgression(axes(d), days, conditions, definitions(d));
    if d == 3 % legend beside the top-right panel, without shrinking it
        position = axes(d).Position;
        legend(axes(d), handles, cellstr(conditions), 'Box', 'off', 'FontSize', 8, ...
            'Location', 'eastoutside');
        axes(d).Position = position;
    end
end
end

function fig = conditionFigure(days, definitions, animal)
[fig, axes] = gridFigure(animal, numel(definitions), 300, 300);
conditions = orderedConditions(days);
colors = durationColor(arrayfun(@(c) days.pulseDuration_ms(find(days.condition == c, 1)), conditions));
for d = 1:numel(definitions)
    values = arrayfun(@(c) days.(definitions(d).field)(days.condition == c), conditions, ...
        'UniformOutput', false);
    barScatter(axes(d), values, colors, cellstr(conditions));
    if numel(conditions) > 3
        xtickangle(axes(d), 30);
    end
    ylabel(axes(d), definitions(d).ylabel);
    title(axes(d), definitions(d).label);
end
end

%% ------------------------------------------------------------------ panels

function handles = drawProgression(ax, days, conditions, definition)
% One dot per session at its session number. Color = pulse duration; marker =
% power, so two settings with the same duration stay distinguishable.
hold(ax, 'on');
session = (1:height(days))';
markers = {'o', 's', '^', 'd'};
powers = unique(days.power_mW(~isnan(days.power_mW)));
handles = gobjects(numel(conditions), 1);
for c = 1:numel(conditions)
    rows = days.condition == conditions(c);
    first = find(rows, 1);
    marker = markers{min(max([find(powers == days.power_mW(first)), 1]), numel(markers))};
    handles(c) = scatter(ax, session(rows), days.(definition.field)(rows), 45, ...
        durationColor(days.pulseDuration_ms(first)), marker, 'filled', ...
        'MarkerEdgeColor', 'k', 'LineWidth', 0.5);
end
xlim(ax, [0.5, height(days) + 0.5]);
set(ax, 'XTick', session(1:max(1, ceil(height(days) / 15)):end));
yl = ylim(ax);
ylim(ax, [min(0, yl(1)), yl(2) * 1.05]);
xlabel(ax, 'Session'); ylabel(ax, definition.ylabel);
title(ax, definition.label);
styleAxes(ax);
end
