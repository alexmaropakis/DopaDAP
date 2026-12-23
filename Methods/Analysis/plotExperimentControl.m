function fig = plotExperimentControl(summary, controlAnimal, options)
% plotExperimentControl  The control animal against the experimental animals,
% every measure, at the stim setting(s) the control ran (unless
% matchConditions is false). Mean +/- SEM across sessions, one point per
% session. With one control animal this shows where it sits; it is not a test.

arguments
    summary table
    controlAnimal (1,:) char
    options.matchConditions logical = true
    options.outputDir (1,:) char = ''
    options.save logical = true
end

[isControl, label] = controlSplit(summary.animal, controlAnimal);
if isempty(label)
    warning('plotExperimentControl: no sessions for control animal "%s".', controlAnimal);
    fig = gobjects(1);
    return
end
if options.matchConditions
    keep = ismember(summary.condition, unique(summary.condition(isControl)));
    summary = summary(keep, :);
    isControl = isControl(keep);
end
if ~any(~isControl)
    warning('plotExperimentControl: no experimental animal ran the control''s setting.');
    fig = gobjects(1);
    return
end

definitions = animalMetricDefinitions();
palette = dopaPalette();
[fig, axes] = gridFigure(sprintf('Control (%s) vs Experimental', label), numel(definitions));
for d = 1:numel(definitions)
    v = summary.(definitions(d).field);
    barScatter(axes(d), {v(isControl), v(~isControl)}, ...
        [palette.neutral.dark; palette.(definitions(d).color).dark], {'Control', 'Experimental'});
    ylabel(axes(d), definitions(d).ylabel);
    title(axes(d), definitions(d).label);
end

if options.save
    saveFigure(fig, options.outputDir, 'Experiment_VsControl');
end
end
