function figs = plotSession(session, options)
% plotSession  The single-session summary, as three figures:
%
%   _SessionRaster    every event of the session, then a close-up of the
%                     busiest stretch
%   _SessionOverview  cumulative count and rolling rate (how much, how fast),
%                     event counts and stim per press
%   _SessionMeasures  interval, press duration, stim interval, gap and
%                     post-stim latency against session time, each with its
%                     own distribution directly underneath it
%
% Three more figures follow: plotSessionIntervals (the structure of the
% intervals), plotSessionBursts (how continuous the behavior was) and
% plotSessionReward (the intervals around a press that earned stim after a
% failed one). All four handles come back.
%
% Color means the same thing in every panel of every figure (see dopaPalette):
% pink is the animal's own behavior, blue is stim, green is the gaps between
% bouts, and anything split in two uses the two shades of its own hue.
%
% INPUTS
%   session - as returned by loadSession.m
%
% OPTIONS
%   boutThreshold_s - idle time longer than this is a gap, not an interval
%   longGap_s       - gaps longer than this are drawn as the dark shade
%   zoomWindow_s    - width of the zoom panel
%   rateWindow_min  - width of the sliding window behind the rolling rate
%   outputDir       - defaults to the session's own folder
%   save            - write the figures to disk
%
% OUTPUT
%   figs - [raster, overview, measures, intervals, bursts, reward history]

arguments
    session struct
    options.boutThreshold_s double = 2
    options.longGap_s double = 10
    options.zoomWindow_s double = 30
    options.rateWindow_min double = 1
    options.outputDir (1,:) char = ''
    options.save logical = true
end

palette = dopaPalette();
metrics = sessionMetrics(session, options.boutThreshold_s);
if isempty(metrics.behaviorChannels)
    warning('plotSession: %s recorded no behavior events -- nothing to plot.', session.name);
    figs = gobjects(1);
    return
end

behavior = metrics.behavior;
tEnd_min = metrics.tEnd_min;

%% Layout, in pixels, shared by all three figures
square = 340; barWidth = 250; histHeight = 250;
rasterHeight = 280; zoomHeight = 180;
left = 110; top = 90; gutterX = 150; gutterY = 135;
column = left + (0:4) * (square + gutterX);
fullWidth = column(5) + square + 40;

%% Figure 1 -- the session as it happened: every event, then a close-up
rasterWidth = column(5) + square - column(1); % the rasters are the only panels length helps
zoomTop = top + rasterHeight + gutterY;
canvas = struct('width', fullWidth, 'height', zoomTop + zoomHeight + 90);
rasterFig = sessionFigure(canvas, session.name);
drawRaster(panelAxes(rasterFig, canvas, column(1), top, rasterWidth, rasterHeight), ...
    metrics, palette, options.longGap_s);
drawZoom(panelAxes(rasterFig, canvas, column(1), zoomTop, rasterWidth, zoomHeight), ...
    session, metrics, options.zoomWindow_s);

%% Figure 2 -- how much, how fast, how many, how efficiently
efficiencyLeft = column(3) + barWidth + gutterX;
canvas = struct('width', efficiencyLeft + barWidth + 40, 'height', top + square + 90);
overviewFig = sessionFigure(canvas, session.name);
drawCumulative(panelAxes(overviewFig, canvas, column(1), top, square, square), metrics, palette);
drawRate(panelAxes(overviewFig, canvas, column(2), top, square, square), ...
    metrics, palette, options.rateWindow_min);
drawCounts(panelAxes(overviewFig, canvas, column(3), top, barWidth, square), metrics, palette);
drawEfficiency(panelAxes(overviewFig, canvas, efficiencyLeft, top, barWidth, square), ...
    metrics, palette);

%% Figure 3 -- one measure per column, over time and then as a distribution
% Each column carries two versions of its measure. The scatter plots .values,
% within-bout only, where a handful of minutes-long pauses would otherwise set
% the axis and bury the working pace. The distribution plots .all, every value
% with the threshold drawn in: the split between working and pausing is the
% whole point of that panel, and a distribution cut off at the threshold cannot
% be used to check the threshold.
%
% .splitAt with .split draws the two sides in the two shades of the hue --
% for the gaps, where short pauses and real disengagement are different things.
measures = struct( ...
    'label',   {sprintf('%s (s)', metrics.noun.interval), 'Press duration (ms)', ...
                'Inter-stim interval (s)', 'Gap duration (s)', 'Post-stim latency (s)'}, ...
    'time',    {metrics.ipiTime_min, behavior.onset/60, metrics.isiTime_min, ...
                metrics.gapTime_min, metrics.postStimTime_min}, ...
    'values',  {metrics.ipi_s, behavior.duration_s*1000, metrics.isi_s, ...
                metrics.gap_s, metrics.postStim_s}, ...
    'all',     {metrics.ipiAll_s, behavior.duration_s*1000, metrics.isiAll_s, ...
                metrics.gap_s, metrics.postStimAll_s}, ...
    'color',   {palette.behavior, palette.behavior, palette.stim, palette.gap, palette.ratio}, ...
    'unit',    {'s', 'ms', 's', 's', 's'}, ...
    'splitAt', {options.boutThreshold_s, [], options.boutThreshold_s, options.longGap_s, ...
                options.boutThreshold_s}, ...
    'split',   {false, false, false, true, false});

histTop = top + square + gutterY;
canvas = struct('width', fullWidth, 'height', histTop + histHeight + 80);
measuresFig = sessionFigure(canvas, session.name);
for m = 1:numel(measures)
    drawOverTime(panelAxes(measuresFig, canvas, column(m), top, square, square), ...
        measures(m), tEnd_min, palette.neutral.dark);
    drawDistribution(panelAxes(measuresFig, canvas, column(m), histTop, square, histHeight), ...
        measures(m));
end

%% Save, then the figures that follow
outDir = options.outputDir;
if isempty(outDir)
    outDir = session.path; % beside the recording it came from
end
if options.save
    saveFigure(rasterFig,   outDir, [session.name '_SessionRaster']);
    saveFigure(overviewFig, outDir, [session.name '_SessionOverview']);
    saveFigure(measuresFig, outDir, [session.name '_SessionMeasures']);
end

figs = [rasterFig, overviewFig, measuresFig, ...
    plotSessionIntervals(session, metrics, outputDir=outDir, save=options.save), ...
    plotSessionBursts(session, metrics, outputDir=outDir, save=options.save), ...
    plotSessionReward(session, rewardHistory(session), outputDir=outDir, save=options.save)];

end

%% ------------------------------------------------------------------ panels

function drawRaster(ax, metrics, palette, longGap_s)
% Every event as a tick, stim under behavior, with the long gaps shaded behind
% both so disengagement is visible at a glance. Only the long ones: shading
% every pause over a couple of seconds washes the whole panel green.
hold(ax, 'on');
isLong    = metrics.gap_s > longGap_s;
longStart = metrics.gapTime_min(isLong) - metrics.gap_s(isLong)/60;
longEnd   = metrics.gapTime_min(isLong);
for g = 1:numel(longStart)
    patch(ax, [longStart(g) longEnd(g) longEnd(g) longStart(g)], [-0.1 -0.1 2.1 2.1], ...
        palette.gap.dark, 'FaceAlpha', 0.22, 'EdgeColor', 'none');
end
eventTicks(ax, metrics.behavior.onset/60, 1.15, 1.95, palette.behavior.dark);
eventTicks(ax, metrics.stim.onset/60,     0.05, 0.85, palette.stim.dark);

xlim(ax, [0 metrics.tEnd_min]); ylim(ax, [-0.1 2.1]);
yticks(ax, [0.45 1.55]); yticklabels(ax, {metrics.stimName, metrics.behaviorName});
xlabel(ax, 'Session time (min)');
styleAxes(ax);
end

function drawZoom(ax, session, metrics, zoomWindow_s)
% The same events again, close up on the densest stretch of behavior -- the
% only place the timing between a press and its stim is actually readable.
channels = metrics.channels;
window = densestWindow(metrics.behavior.onset, zoomWindow_s, metrics.window_s);
hold(ax, 'on');

levels = zeros(numel(channels), 1);
names  = strings(numel(channels), 1);
for c = 1:numel(channels)
    levels(c) = 1 - 0.25*(c-1);
    names(c)  = channelDisplayName(channels(c));
    color = channelColor(channels(c));
    [x, y] = stepCoords(session.timeseriesTable, channels(c));
    inWindow = x >= window(1) & x <= window(2);
    x = x(inWindow); y = y(inWindow) * levels(c);
    if isempty(x)
        continue
    end
    patch(ax, [x; flipud(x)], [y; zeros(size(y))], color, 'FaceAlpha', 0.35, 'EdgeColor', 'none');
    plot(ax, x, y, 'Color', color, 'LineWidth', 1.2);
end

xlim(ax, window); ylim(ax, [0 1.15]);
yticks(ax, sort(levels)); yticklabels(ax, flip(cellstr(names)));
xlabel(ax, 'Session time (s)');
styleAxes(ax);
end

function drawCumulative(ax, metrics, palette)
% Behavior accumulating over the session, with the stim it earned running just
% above the curve -- so a stretch that stopped earning stim shows up as a
% length of curve with no dots over it.
hold(ax, 'on');
count  = (0:numel(metrics.behavior.onset))';
tCurve = [0; metrics.behavior.onset/60];

handles = stairs(ax, tCurve, count, 'Color', palette.behavior.dark, 'LineWidth', 1.6);
labels  = {metrics.behaviorName};
if ~isempty(metrics.stim.onset)
    offset = 0.03 * max(numel(metrics.behavior.onset), 1); % drawn on the curve, the line covers them
    stimCount = interp1(tCurve, count, metrics.stim.onset/60, 'previous', 'extrap') + offset;
    handles(end+1) = scatter(ax, metrics.stim.onset/60, stimCount, 7, palette.stim.dark, ...
        'filled', 'MarkerFaceAlpha', 0.6);
    labels{end+1} = metrics.stimName;
end

xlim(ax, [0 metrics.tEnd_min]); ylim(ax, [0 numel(metrics.behavior.onset)*1.06 + 1]);
xlabel(ax, 'Session time (min)'); ylabel(ax, sprintf('Cumulative %s', metrics.noun.plural));
legend(ax, handles, labels, 'Box', 'off', 'Location', 'northwest', 'FontSize', 8);
styleAxes(ax);
end

function drawRate(ax, metrics, palette, rateWindow_min)
% Presses per minute in a sliding window: the cumulative curve says how much in
% total, this says how fast at any moment, which is where a slow-down shows.
hold(ax, 'on');
[t_min, rate] = rollingRate(metrics.behavior.onset, metrics.window_s, rateWindow_min);
plot(ax, t_min, rate, '-', 'Color', palette.behavior.dark, 'LineWidth', 1.4);

xlim(ax, [0 metrics.tEnd_min]); ylim(ax, [0 max([rate; 1])*1.1]);
xlabel(ax, 'Session time (min)'); ylabel(ax, sprintf('%s per min', metrics.noun.rate));
styleAxes(ax);
end

function drawCounts(ax, metrics, palette)
% How many events of each kind the session held.
hold(ax, 'on');
counts = [numel(metrics.behavior.onset), numel(metrics.stim.onset)];
colors = {palette.behavior.dark, palette.stim.dark};
for i = 1:2
    bar(ax, i, counts(i), 0.5, 'FaceColor', colors{i}, 'FaceAlpha', 0.5, 'EdgeColor', 'none');
    text(ax, i, counts(i), sprintf(' %d', counts(i)), 'HorizontalAlignment', 'center', ...
        'VerticalAlignment', 'bottom', 'FontName', 'Helvetica', 'FontSize', 9);
end

xlim(ax, [0.4 2.6]); ylim(ax, [0 max(counts)*1.15 + 1]);
xticks(ax, [1 2]); xticklabels(ax, {metrics.behaviorName, metrics.stimName});
xlabel(ax, 'Event type'); ylabel(ax, 'Events');
styleAxes(ax);
end

function drawEfficiency(ax, metrics, palette)
% Stim delivered per behavior event: 100% means every press earned one.
efficiency = 100 * numel(metrics.stim.onset) / max(numel(metrics.behavior.onset), 1);
hold(ax, 'on');
bar(ax, 1, efficiency, 0.45, 'FaceColor', palette.ratio.dark, 'FaceAlpha', 0.5, 'EdgeColor', 'none');
text(ax, 1, efficiency, sprintf(' %.1f%%', efficiency), 'HorizontalAlignment', 'center', ...
    'VerticalAlignment', 'bottom', 'FontName', 'Helvetica', 'FontSize', 9);

xlim(ax, [0.5 1.5]); ylim(ax, [0 max(efficiency, 1)*1.15]);
xticks(ax, []);
xlabel(ax, sprintf('# Stim / # %s', metrics.noun.singular));
ylabel(ax, 'Efficiency Ratio (%)');
styleAxes(ax);
end

function drawOverTime(ax, measure, tEnd_min, neutral)
% One measurement per event against when it happened, so drift across the
% session is visible rather than averaged away. Log y, because these values
% bunch near zero with a long tail: linear, every point stacks on the bottom
% edge and the trend is unreadable.
%
% A split measure instead draws its two sides in two shades against a linear
% axis and marks the threshold. For the gaps that is the more useful panel:
% when the animal disengaged matters more than whether the pauses grew.
if isempty(measure.values)
    emptyPanel(ax, 'Session time (min)', measure.label);
    return
end
hold(ax, 'on');
yName = measure.label;

if measure.split
    isLong = measure.values > measure.splitAt;
    hShort = plot(ax, measure.time(~isLong), measure.values(~isLong), 'o', 'MarkerSize', 3, ...
        'MarkerFaceColor', measure.color.light, 'MarkerEdgeColor', 'none');
    hLong = plot(ax, measure.time(isLong), measure.values(isLong), 'o', 'MarkerSize', 3.5, ...
        'MarkerFaceColor', measure.color.dark, 'MarkerEdgeColor', 'none');
    yline(ax, measure.splitAt, ':', 'Color', neutral, 'LineWidth', 1, 'HandleVisibility', 'off');
    ylim(ax, [0 max(measure.values)*1.05]);
    legend(ax, [hShort hLong], ...
        {sprintf('< %g %s', measure.splitAt, measure.unit), ...
         sprintf('> %g %s', measure.splitAt, measure.unit)}, ...
        'Box', 'off', 'Location', 'northeast', 'FontSize', 8);
else
    plot(ax, measure.time, measure.values, 'o', 'MarkerSize', 3, ...
        'MarkerFaceColor', measure.color.dark, 'MarkerEdgeColor', 'none');
    set(ax, 'YScale', 'log');
    ylim(ax, decadeLimits(measure.values));
    trendLine(ax, measure.time, measure.values, [0.2 0.2 0.2]);
    yName = logAxisLabel(yName);
end

xlim(ax, [0 tEnd_min]);
xlabel(ax, 'Session time (min)'); ylabel(ax, yName);
styleAxes(ax);
end

function drawDistribution(ax, measure)
% The same measure as a distribution, on a log axis where its modes separate,
% with its median marked. Whether to mark two medians is detected from the
% distribution itself (distributionMedians), not assumed from where the
% threshold happens to fall.
if isempty(measure.all)
    emptyPanel(ax, measure.label, 'Count');
    return
end
edges = logHistogramEdges(measure.all);
hold(ax, 'on');

if measure.split
    below = measure.all <= measure.splitAt;
    histogram(ax, measure.all(below),  edges, 'FaceColor', measure.color.light, 'EdgeColor', 'none');
    histogram(ax, measure.all(~below), edges, 'FaceColor', measure.color.dark,  'EdgeColor', 'none');
else
    histogram(ax, measure.all, edges, 'FaceColor', measure.color.dark, 'EdgeColor', 'none');
end
if ~isempty(measure.splitAt)
    xline(ax, measure.splitAt, ':', 'Color', [0.2 0.2 0.2], 'LineWidth', 1.2);
end
medianLines(ax, distributionMedians(measure.all, edges), [0.2 0.2 0.2]);

set(ax, 'XScale', 'log');
xlim(ax, [edges(1) edges(end)]);
xlabel(ax, logAxisLabel(measure.label)); ylabel(ax, 'Count');
styleAxes(ax);
end

%% ------------------------------------------------------------------ helpers

function [t_min, rate] = rollingRate(onset_s, window_s, rateWindow_min)
% Events per minute on a fine time grid, counting what falls in a window
% centred on each point. At the two ends the window is cut short by the
% recording, so the count is divided by the part that actually exists --
% otherwise every session appears to start and finish slowly.
step_s = 5;
half_s = rateWindow_min * 60 / 2;
t_s    = window_s(1):step_s:window_s(2);
from_s = max(t_s - half_s, window_s(1));
to_s   = min(t_s + half_s, window_s(2));

counts = arrayfun(@(a,b) sum(onset_s >= a & onset_s < b), from_s, to_s);
rate   = (counts ./ ((to_s - from_s) / 60))';
t_min  = (t_s / 60)';
end

function [x, y] = stepCoords(timeseriesTable, channel)
% Segments are contiguous, so repeating each one's value at its start and end
% draws a true staircase: flat across a segment, vertical at each boundary.
starts = timeseriesTable.segmentStart_s(:)';
ends   = timeseriesTable.segmentEnd_s(:)';
values = double(timeseriesTable.(channel + "_active")(:)');
x = reshape([starts; ends], [], 1);
y = reshape([values; values], [], 1);
end

function window = densestWindow(eventTimes, width_s, bounds)
% The width_s-wide window holding the most events, so the zoom always lands on
% activity instead of an arbitrary stretch of nothing.
if isempty(eventTimes)
    window = [bounds(1), min(bounds(1) + width_s, bounds(2))];
    return
end
counts = arrayfun(@(t) sum(eventTimes >= t & eventTimes < t + width_s), eventTimes);
[~, best] = max(counts);
window = [eventTimes(best), min(eventTimes(best) + width_s, bounds(2))];
end
