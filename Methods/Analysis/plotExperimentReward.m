function fig = plotExperimentReward(sessions, options)
% plotExperimentReward  The reward-history analysis pooled across the cohort,
% which is where condition b finally has the numbers to be testable.
%
% Two units, on purpose:
%   distributions  every event from every session (the shape is a property of
%                  the events)
%   bars and tests one point per animal, each animal's median (events within a
%                  mouse are not independent)
%
% INPUTS
%   sessions - struct array from loadSession, the experimental cohort
%
% OPTIONS
%   outputDir - where the figure is written
%   save      - write the figure to disk

arguments
    sessions struct
    options.outputDir (1,:) char = ''
    options.save logical = true
end

palette = dopaPalette();
[pooled, perAnimal, animals] = gatherHistory(sessions);
if isempty(animals)
    fig = gobjects(1);
    return
end

conditions = struct( ...
    'name',  {'ILI_a', 'ILI_b'}, ...
    'title', {'After 1 failed press', 'After 2 failed presses'}, ...
    'pooled', {pooled.a, pooled.b}, ...
    'animal', {perAnimal.a, perAnimal.b}, ...
    'color', {palette.behavior, palette.ratio});

%% Layout
square = 430;
left = 110; top = 110; gutterX = 170; gutterY = 190;
column = left + (0:2) * (square + gutterX);
row    = top + (0:1) * (square + gutterY);

canvas.width  = column(3) + square + 50;
canvas.height = row(2) + square + 120;
fig = sessionFigure(canvas, 'Reward History');

ax = panelAxes(fig, canvas, column(1), row(1), square, square);
drawPooledDistribution(ax, conditions(1));

ax = panelAxes(fig, canvas, column(2), row(1), square, square);
drawPooledDistribution(ax, conditions(2));

ax = panelAxes(fig, canvas, column(3), row(1), square, square);
drawAnimalPaired(ax, conditions);

ax = panelAxes(fig, canvas, column(1), row(2), square, square);
drawAnimalBars(ax, conditions);

ax = panelAxes(fig, canvas, column(2), row(2), square, square);
drawEffectPerAnimal(ax, conditions, animals);

ax = panelAxes(fig, canvas, column(3), row(2), square, square);
drawEventCounts(ax, conditions, animals);

%% Save
if options.save
    saveFigure(fig, options.outputDir, 'Experiment_RewardHistory');
end

end

%% ------------------------------------------------------------------ panels

function drawPooledDistribution(ax, condition)
% Every event from every session, pre against post laser; dashed lines are the
% medians.
xName = 'Inter-lever interval (s)';
if isempty(condition.pooled.pre)
    emptyPanel(ax, logAxisLabel(xName), 'Count');
    title(ax, condition.title);
    return
end
hold(ax, 'on');

edges = logHistogramEdges([condition.pooled.pre; condition.pooled.post]);
hPre  = histogram(ax, condition.pooled.pre,  edges, 'FaceColor', condition.color.light, ...
    'EdgeColor', 'none', 'FaceAlpha', 0.75);
hPost = histogram(ax, condition.pooled.post, edges, 'FaceColor', condition.color.dark, ...
    'EdgeColor', 'none', 'FaceAlpha', 0.6);
medianLines(ax, distributionMedians(condition.pooled.pre, edges),  condition.color.light*0.7);
medianLines(ax, distributionMedians(condition.pooled.post, edges), condition.color.dark*0.7);

set(ax, 'XScale', 'log');
xlim(ax, [edges(1) edges(end)]);
ylim(ax, [0 max(ylim(ax))*1.3]);
xlabel(ax, logAxisLabel(xName)); ylabel(ax, 'Count');
title(ax, condition.title);
legend(ax, [hPre hPost], {'Pre-laser', 'Post-laser'}, 'Box', 'off', ...
    'Location', 'northeast', 'FontSize', 8);
styleAxes(ax);
end

function drawAnimalPaired(ax, conditions)
% One point per animal, median pre against median post. Below the diagonal is
% an animal that came back to the lever faster after the laser.
hold(ax, 'on');
handles = gobjects(0);
labels = {};
notes = {};
allValues = [];
for c = 1:numel(conditions)
    pre  = conditions(c).animal.pre;
    post = conditions(c).animal.post;
    ok = ~isnan(pre) & ~isnan(post);
    if ~any(ok)
        continue
    end
    color = conditions(c).color.dark;
    handles(end+1) = plot(ax, pre(ok), post(ok), 'o', 'MarkerSize', 7, ...
        'MarkerFaceColor', color, 'MarkerEdgeColor', 'k', 'LineWidth', 0.5); %#ok<AGROW>
    labels{end+1} = conditions(c).name; %#ok<AGROW>
    test = compareIntervals(pre(ok), post(ok), paired=true);
    notes{end+1} = sprintf('\\color[rgb]{%g %g %g}p = %s, %s', color, ...
        formatPValue(test.p), effectText(test.ratio)); %#ok<AGROW>
    allValues = [allValues; pre(ok); post(ok)]; %#ok<AGROW>
end
xName = logAxisLabel('Median pre-laser ILI (s)');
yName = logAxisLabel('Median post-laser ILI (s)');
if isempty(handles)
    emptyPanel(ax, xName, yName);
    title(ax, 'Per animal');
    return
end

limits = decadeLimits(allValues);
plot(ax, limits, limits, '--', 'Color', [0.6 0.6 0.6], 'LineWidth', 1, ...
    'HandleVisibility', 'off');
set(ax, 'XScale', 'log', 'YScale', 'log');
xlim(ax, limits); ylim(ax, limits);
xlabel(ax, xName); ylabel(ax, yName);
title(ax, 'Per animal');
legend(ax, handles, labels, 'Box', 'off', 'Location', 'southeast', 'FontSize', 8);
cornerNote(ax, notes, 'k', 'northwest');
styleAxes(ax);
end

function drawAnimalBars(ax, conditions)
% Animal medians pre and post laser; brackets are the paired tests, since pre
% and post are the same animals measured twice.
values = {conditions(1).animal.pre, conditions(1).animal.post, ...
          conditions(2).animal.pre, conditions(2).animal.post};
values = cellfun(@(v) v(~isnan(v)), values, 'UniformOutput', false);
if all(cellfun('isempty', values))
    emptyPanel(ax, '', 'Inter-lever interval (s)');
    title(ax, 'Pre vs post laser');
    return
end
colors = [conditions(1).color.light; conditions(1).color.dark; ...
          conditions(2).color.light; conditions(2).color.dark];
barScatter(ax, values, colors, {'ILI_a', 'ILI_{post-a}', 'ILI_b', 'ILI_{post-b}'});

peak = max(vertcat(values{:}));
step = 0.1 * peak;
level = peak + step;
for c = 1:numel(conditions)
    pre = conditions(c).animal.pre; post = conditions(c).animal.post;
    ok = ~isnan(pre) & ~isnan(post);
    test = compareIntervals(pre(ok), post(ok), paired=true);
    if isnan(test.p)
        continue
    end
    significanceBracket(ax, 2*c-1, 2*c, level, step/2, test.stars);
    level = level + step*1.5;
end

ylim(ax, [0, max(level + step, 1)]);
ylabel(ax, 'Inter-lever interval (s)');
title(ax, 'Pre vs post laser');
styleAxes(ax);
end

function drawEffectPerAnimal(ax, conditions, animals)
% Each animal's median post / median pre. Below 1 is a speed-up.
hold(ax, 'on');
handles = gobjects(0);
labels = {};
allRatios = [];
for c = 1:numel(conditions)
    ratio = conditions(c).animal.post ./ conditions(c).animal.pre;
    ok = ~isnan(ratio) & isfinite(ratio) & ratio > 0;
    if ~any(ok)
        continue
    end
    offset = (c - 1.5) * 0.18;
    handles(end+1) = plot(ax, find(ok) + offset, ratio(ok), 'o', 'MarkerSize', 7, ...
        'MarkerFaceColor', conditions(c).color.dark, 'MarkerEdgeColor', 'k', ...
        'LineWidth', 0.5); %#ok<AGROW>
    labels{end+1} = conditions(c).name; %#ok<AGROW>
    allRatios = [allRatios; ratio(ok)]; %#ok<AGROW>
end
yName = 'Post / pre median ILI';
if isempty(handles)
    emptyPanel(ax, 'Animal', yName);
    title(ax, 'Effect per animal');
    return
end
yline(ax, 1, '--', 'Color', [0.6 0.6 0.6], 'LineWidth', 1, 'HandleVisibility', 'off');

xlim(ax, [0.4, numel(animals) + 0.6]);
xticks(ax, 1:numel(animals)); xticklabels(ax, cellstr(animals));
xtickangle(ax, 25);
set(ax, 'YScale', 'log', 'TickLabelInterpreter', 'none'); % underscores in animal names
% Keep 1 in view, with headroom for the legend.
span = [min([allRatios; 1]), max([allRatios; 1])];
ylim(ax, [span(1)*0.7, span(2)*2]);
yticks(ax, [0.125 0.25 0.5 1 2 4 8]); yticklabels(ax, {'1/8', '1/4', '1/2', '1', '2', '4', '8'});
ylabel(ax, yName);
title(ax, 'Effect per animal');
legend(ax, handles, labels, 'Box', 'off', 'Location', 'northwest', 'FontSize', 8);
styleAxes(ax);
end

function drawEventCounts(ax, conditions, animals)
% How many events each animal contributed to each condition.
hold(ax, 'on');
handles = gobjects(0);
for c = 1:numel(conditions)
    counts = reshape(conditions(c).animal.n, 1, []);
    offset = (c - 1.5) * 0.3;
    handles(end+1) = bar(ax, (1:numel(animals)) + offset, counts, 0.28, ...
        'FaceColor', conditions(c).color.dark, 'EdgeColor', 'none', ...
        'ShowBaseLine', 'off'); %#ok<AGROW>
end

xlim(ax, [0.4, numel(animals) + 0.6]);
xticks(ax, 1:numel(animals)); xticklabels(ax, cellstr(animals));
xtickangle(ax, 25);
set(ax, 'TickLabelInterpreter', 'none'); % underscores in animal names
ylim(ax, [0, max(ylim(ax))*1.2]); % headroom for the legend
ylabel(ax, 'Events');
title(ax, 'Events per animal');
legend(ax, handles, {conditions.name}, 'Box', 'off', 'Location', 'northwest', 'FontSize', 8);
styleAxes(ax);
end

%% ------------------------------------------------------------------ helpers

function [pooled, perAnimal, animals] = gatherHistory(sessions)
% Every session's reward history, pooled across the cohort for the
% distributions and reduced to one median per animal for the tests. animals is
% a column, matching the per-animal medians.
animals = unique(string({sessions.animal}), 'stable');
animals = animals(:);
blank = struct('pre', [], 'post', []);
pooled = struct('a', blank, 'b', blank);
byAnimal = struct('a', {cell(numel(animals),1)}, 'b', {cell(numel(animals),1)});

for s = 1:numel(sessions)
    if isempty(sessions(s).params.activeStim)
        continue
    end
    history = rewardHistory(sessions(s));
    a = find(animals == string(sessions(s).animal), 1);
    for name = ["a", "b"]
        data = history.(name);
        pooled.(name).pre  = [pooled.(name).pre;  data.pre];
        pooled.(name).post = [pooled.(name).post; data.post];
        byAnimal.(name){a} = [byAnimal.(name){a}; data.pre, data.post];
    end
end

for name = ["a", "b"]
    medians = nan(numel(animals), 2);
    counts  = zeros(numel(animals), 1);
    for a = 1:numel(animals)
        events = byAnimal.(name){a};
        counts(a) = size(events, 1);
        if counts(a) > 0
            medians(a,:) = median(events, 1);
        end
    end
    perAnimal.(name) = struct('pre', medians(:,1), 'post', medians(:,2), 'n', counts);
end

end

function text = effectText(ratio)
% The ratio of medians (post / pre) as a speed-up or slow-down.
if isnan(ratio)
    text = 'no change';
elseif ratio <= 1
    text = sprintf('%.0f%% faster post-laser', 100*(1 - ratio));
else
    text = sprintf('%.0f%% slower post-laser', 100*(ratio - 1));
end
end

function significanceBracket(ax, x1, x2, y, tick, label)
% A bracket between two bars, labelled with the test's stars.
plot(ax, [x1 x1 x2 x2], [y-tick y y y-tick], '-', 'Color', 'k', ...
    'LineWidth', 0.8, 'HandleVisibility', 'off');
text(ax, (x1+x2)/2, y, label, 'HorizontalAlignment', 'center', ...
    'VerticalAlignment', 'bottom', 'FontName', 'Helvetica', 'FontSize', 9);
end
