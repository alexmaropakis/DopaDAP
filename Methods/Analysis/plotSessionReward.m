function fig = plotSessionReward(session, history, options)
% plotSessionReward  The fourth session figure: the intervals around a press
% that earned stim, split by how many failed presses came first.
%
% rewardHistory picks out rewarded presses that followed exactly one failed
% press (condition a) or exactly two (condition b), and pairs the interval
% INTO each (ILI_a / ILI_b) with the interval OUT of it (ILI-post). Both are
% within-bout only. Condition b is usually thin in a single session; pool
% sessions to test it properly.
%
%   top     raster aligned on the rewarded press (stim pulse shaded);
%           before/after distributions for a and for b
%   bottom  paired scatter against the diagonal; medians of all four groups
%           with paired tests; a's intervals over the session
%
% INPUTS
%   session - as returned by loadSession.m
%   history - from rewardHistory; computed here if not given
%
% OPTIONS
%   outputDir - defaults to the session's own folder
%   save      - write the figure to disk
%
% OUTPUT
%   fig - the figure handle, or an empty handle if the session had no stim

arguments
    session struct
    history struct = rewardHistory(session)
    options.outputDir (1,:) char = ''
    options.save logical = true
end

palette = dopaPalette();
if history.nRewarded == 0
    fig = gobjects(1);
    return
end

% Condition a in the behavior hue, b in the ratio hue; light = before the
% stim, dark = after.
conditions = struct( ...
    'name',  {'ILI_a', 'ILI_b'}, ...
    'title', {'After 1 failed press', 'After 2 failed presses'}, ...
    'data',  {history.a, history.b}, ...
    'color', {palette.behavior, palette.ratio});

%% Layout: three squares across, two rows
square = 430;
left = 110; top = 90; gutterX = 150; gutterY = 135;
column = left + (0:2) * (square + gutterX);
row    = top + (0:1) * (square + gutterY);

canvas.width  = column(3) + square + 50;
canvas.height = row(2) + square + 90;
fig = sessionFigure(canvas, session.name);

ax = panelAxes(fig, canvas, column(1), row(1), square, square);
drawAlignedRaster(ax, conditions, history, palette);

ax = panelAxes(fig, canvas, column(2), row(1), square, square);
drawPrePost(ax, conditions(1));

ax = panelAxes(fig, canvas, column(3), row(1), square, square);
drawPrePost(ax, conditions(2));

ax = panelAxes(fig, canvas, column(1), row(2), square, square);
drawPairedScatter(ax, conditions);

ax = panelAxes(fig, canvas, column(2), row(2), square, square);
drawComparison(ax, conditions);

ax = panelAxes(fig, canvas, column(3), row(2), square, square);
drawOverSession(ax, conditions(1), session.params.window_s(2)/60);

%% Save
if options.save
    outDir = options.outputDir;
    if isempty(outDir)
        outDir = session.path;
    end
    saveFigure(fig, outDir, [session.name '_SessionReward']);
end

end

%% ------------------------------------------------------------------ panels

function drawAlignedRaster(ax, conditions, history, palette)
% One row per event, aligned on the rewarded press; presses before it light,
% after it dark; the stim pulse shaded blue.
titleText = 'Presses around the rewarded press';
total = conditions(1).data.n + conditions(2).data.n;
if total == 0
    emptyPanel(ax, 'Time from rewarded press (s)', 'Event');
    title(ax, titleText);
    return
end
hold(ax, 'on');

pulse_s = history.stimDuration_s;
if ~isnan(pulse_s)
    patch(ax, [0 pulse_s pulse_s 0], [0 0 total+1 total+1], palette.stim.dark, ...
        'FaceAlpha', 0.18, 'EdgeColor', 'none', 'HandleVisibility', 'off');
end

handles = gobjects(0);
labels = {};
atRow = 0;
for c = 1:numel(conditions)
    data = conditions(c).data;
    if data.n == 0
        continue
    end
    rows = atRow + (1:data.n);
    relative = data.relative;

    % One flat list of ticks and their rows, so each half is a single object.
    rowOf = repelem(rows(:), cellfun(@numel, relative));
    t = vertcat(relative{:});
    before = t < 0;
    eventTicks(ax, t(before),  rowOf(before)-0.4,  rowOf(before)+0.4, ...
        conditions(c).color.light, 0.8);
    eventTicks(ax, t(~before), rowOf(~before)-0.4, rowOf(~before)+0.4, ...
        conditions(c).color.dark, 0.8);

    handles(end+1) = plot(ax, NaN, NaN, '-', 'Color', conditions(c).color.dark, ...
        'LineWidth', 2); %#ok<AGROW>
    labels{end+1} = conditions(c).name; %#ok<AGROW>
    atRow = rows(end);

    if c == 1 && conditions(2).data.n > 0
        yline(ax, atRow + 0.5, '-', 'Color', [0.75 0.75 0.75], 'LineWidth', 1, ...
            'HandleVisibility', 'off');
    end
end
xline(ax, 0, '--', 'Color', [0.2 0.2 0.2], 'LineWidth', 1, 'HandleVisibility', 'off');

xlim(ax, [-history.window_s, history.window_s]);
ylim(ax, [0, total+1]);
set(ax, 'YDir', 'reverse');
xlabel(ax, 'Time from rewarded press (s)'); ylabel(ax, 'Event');
title(ax, titleText);
if numel(handles) > 1
    legend(ax, handles, labels, 'Box', 'off', 'Location', 'northwest', 'FontSize', 8);
end
styleAxes(ax);
end

function drawPrePost(ax, condition)
% The interval into the rewarded press (light) against the interval out of
% it (dark), dashed medians, paired signed-rank test in the corner.
data = condition.data;
xName = logAxisLabel('Inter-lever interval (s)');
titleText = sprintf('%s: %s', condition.name, lower(condition.title));
if data.n == 0
    emptyPanel(ax, xName, 'Count');
    title(ax, titleText);
    return
end
hold(ax, 'on');

edges = logHistogramEdges([data.pre; data.post]);
hPre  = histogram(ax, data.pre,  edges, 'FaceColor', condition.color.light, ...
    'EdgeColor', 'none', 'FaceAlpha', 0.75);
hPost = histogram(ax, data.post, edges, 'FaceColor', condition.color.dark, ...
    'EdgeColor', 'none', 'FaceAlpha', 0.6);
medianLines(ax, distributionMedians(data.pre, edges),  condition.color.light*0.7);
medianLines(ax, distributionMedians(data.post, edges), condition.color.dark*0.7);

test = compareIntervals(data.pre, data.post, paired=true);
set(ax, 'XScale', 'log');
xlim(ax, [edges(1) edges(end)]);
ylim(ax, [0 max(ylim(ax))*1.3]); % headroom for the note and legend
xlabel(ax, xName); ylabel(ax, 'Count');
title(ax, titleText);
legend(ax, [hPre hPost], {'Before stim', 'After stim'}, ...
    'Box', 'off', 'Location', 'northeast', 'FontSize', 8);
cornerNote(ax, testNote(test), condition.color.dark);
styleAxes(ax);
end

function drawPairedScatter(ax, conditions)
% The two intervals of each event against each other; below the diagonal is
% faster after the stim.
xName = logAxisLabel('ILI before stim (s)');
yName = logAxisLabel('ILI after stim (s)');
titleText = 'Before vs after stim';
if conditions(1).data.n + conditions(2).data.n == 0
    emptyPanel(ax, xName, yName);
    title(ax, titleText);
    return
end
hold(ax, 'on');

handles = gobjects(0);
labels = {};
notes = {};
allValues = [];
for c = 1:numel(conditions)
    data = conditions(c).data;
    if data.n == 0
        continue
    end
    color = conditions(c).color.dark;
    handles(end+1) = scatter(ax, data.pre, data.post, 25, color, 'filled', ...
        'MarkerEdgeColor', 'k', 'LineWidth', 0.5); %#ok<AGROW>
    labels{end+1} = conditions(c).name; %#ok<AGROW>
    % One line per condition, in its own color (TeX \color).
    test = compareIntervals(data.pre, data.post, paired=true);
    notes{end+1} = sprintf('\\color[rgb]{%.2f %.2f %.2f}%s', color, ...
        strjoin(testNote(test), ', ')); %#ok<AGROW>
    allValues = [allValues; data.pre; data.post]; %#ok<AGROW>
end

limits = decadeLimits(allValues);
plot(ax, limits, limits, '--', 'Color', [0.6 0.6 0.6], 'LineWidth', 1, 'HandleVisibility', 'off');

set(ax, 'XScale', 'log', 'YScale', 'log');
xlim(ax, limits); ylim(ax, limits);
xlabel(ax, xName); ylabel(ax, yName);
title(ax, titleText);
if numel(handles) > 1
    legend(ax, handles, labels, 'Box', 'off', 'Location', 'southeast', 'FontSize', 8);
end
cornerNote(ax, notes);
styleAxes(ax);
end

function drawComparison(ax, conditions)
% All four intervals: bar at the median, black bootstrap 95% CI, the events
% behind it. Brackets are the paired signed-rank tests, before against after
% within each condition (raw p-values).
groups = struct( ...
    'label',  {'ILI_a', 'ILI_{post-a}', 'ILI_b', 'ILI_{post-b}'}, ...
    'values', {conditions(1).data.pre, conditions(1).data.post, ...
               conditions(2).data.pre, conditions(2).data.post}, ...
    'color',  {conditions(1).color.light, conditions(1).color.dark, ...
               conditions(2).color.light, conditions(2).color.dark});
titleText = 'Interval before vs after stim';

if all(arrayfun(@(g) isempty(g.values), groups))
    emptyPanel(ax, '', 'Inter-lever interval (s)');
    title(ax, titleText);
    return
end
hold(ax, 'on');

peak = 0;
for g = 1:numel(groups)
    values = groups(g).values;
    if isempty(values)
        continue
    end
    middle = median(values);
    ci = bootstrapMedianCI(values);
    bar(ax, g, middle, 0.5, 'FaceColor', groups(g).color, 'FaceAlpha', 0.5, ...
        'EdgeColor', 'none', 'ShowBaseLine', 'off');
    jitter = (rand(numel(values), 1) - 0.5) * 0.3;
    scatter(ax, g + jitter, values, 5, groups(g).color*0.65, 'filled', ...
        'MarkerFaceAlpha', 0.35, 'HandleVisibility', 'off');
    errorbar(ax, g, middle, middle-ci(1), ci(2)-middle, 'k', ...
        'LineWidth', 1.5, 'CapSize', 8, 'HandleVisibility', 'off');
    peak = max(peak, ci(2));
end

% Paired brackets: before against after, within each condition.
step = 0.12 * peak;
level = peak + step;
for c = 1:numel(conditions)
    if conditions(c).data.n == 0
        continue
    end
    test = compareIntervals(conditions(c).data.pre, conditions(c).data.post, paired=true);
    significanceBracket(ax, 2*c-1, 2*c, level, step/2, test);
    level = level + step*1.6;
end

xlim(ax, [0.4, numel(groups)+0.6]); ylim(ax, [0, max(level + step, 1)]);
xticks(ax, 1:numel(groups)); xticklabels(ax, {groups.label});
ylabel(ax, 'Inter-lever interval (s)');
title(ax, titleText);
styleAxes(ax);
end

function drawOverSession(ax, condition, tEnd_min)
% Both intervals against when they happened, to see whether either drifted.
data = condition.data;
yName = logAxisLabel('Inter-lever interval (s)');
titleText = sprintf('%s over the session', condition.name);
if data.n == 0
    emptyPanel(ax, 'Session time (min)', yName);
    title(ax, titleText);
    return
end
hold(ax, 'on');

hPre  = plot(ax, data.time_min, data.pre, 'o', 'MarkerSize', 3.5, ...
    'MarkerFaceColor', condition.color.light, 'MarkerEdgeColor', 'none');
hPost = plot(ax, data.time_min, data.post, 'o', 'MarkerSize', 3.5, ...
    'MarkerFaceColor', condition.color.dark, 'MarkerEdgeColor', 'none');

set(ax, 'YScale', 'log');
ylim(ax, decadeLimits([data.pre; data.post]));
xlim(ax, [0 tEnd_min]);
xlabel(ax, 'Session time (min)'); ylabel(ax, yName);
title(ax, titleText);
legend(ax, [hPre hPost], {'Before stim', 'After stim'}, ...
    'Box', 'off', 'Location', 'northwest', 'FontSize', 8);
styleAxes(ax);
end

%% ------------------------------------------------------------------ helpers

function lines = testNote(test)
% A paired before/after test as two short lines: the p-value, and the change
% in median interval after the stim.
if isnan(test.p)
    lines = {test.label};
    return
end
if test.ratio <= 1
    effect = sprintf('%.0f%% faster post-stim', 100*(1 - test.ratio));
else
    effect = sprintf('%.0f%% slower post-stim', 100*(test.ratio - 1));
end
lines = {sprintf('p = %s', formatPValue(test.p)), effect};
end

function ci = bootstrapMedianCI(values, resamples)
% 95% interval for a median by resampling, from its own seeded stream so the
% figure is reproducible.
if nargin < 2
    resamples = 2000;
end
values = values(~isnan(values));
if numel(values) < 3
    ci = [median(values), median(values)];
    return
end
stream = RandStream('twister', 'Seed', 42);
draws = median(values(randi(stream, numel(values), numel(values), resamples)), 1);
ci = prctile(draws, [2.5 97.5]);
end

function significanceBracket(ax, x1, x2, y, tick, test)
% A bracket between two bars, labelled with the test's p-value.
plot(ax, [x1 x1 x2 x2], [y-tick y y y-tick], '-', 'Color', 'k', ...
    'LineWidth', 0.8, 'HandleVisibility', 'off');
text(ax, (x1+x2)/2, y + tick*0.3, sprintf('p = %s', formatPValue(test.p)), ...
    'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', ...
    'FontName', 'Helvetica', 'FontSize', 8);
end
