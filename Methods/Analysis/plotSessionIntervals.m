function fig = plotSessionIntervals(session, metrics, options)
% plotSessionIntervals  The second session figure: the structure of the
% intervals rather than the count of the events.
%
% One row per measure (press intervals, stim intervals, post-stim latency),
% left to right:
%   1. distribution, first vs second half of the session
%   2. return plot: each value against the next, light to dark with time
%   3. SD1, SD2 and SD1/SD2 in a sliding window
%   4. the return plot in 3D, time as the third axis
%   5. SD1/SD2 at increasing delays (Fishman et al., J Appl Physiol 2012)
%
% Panels 2-5 use within-bout values only; a long pause is the animal walking
% away, not a transition. The distribution keeps every interval so the bout
% threshold can be checked against it.
%
% INPUTS
%   session - as returned by loadSession.m
%   metrics - from sessionMetrics; computed here if not given
%
% OPTIONS
%   window_min - width of the sliding window behind SD1 and SD2
%   outputDir  - defaults to the session's own folder
%   save       - write the figure to disk

arguments
    session struct
    metrics struct = sessionMetrics(session)
    options.window_min double = 5
    options.outputDir (1,:) char = ''
    options.save logical = true
end

palette = dopaPalette();
if isempty(metrics.behaviorChannels)
    fig = gobjects(1);
    return
end

%% Layout: one row per measure
square = 430;
left = 110; top = 90; gutterX = 170; gutterY = 135;
column = left + (0:4) * (square + gutterX);
row    = top + (0:2) * (square + gutterY);

canvas.width  = column(5) + square + 50;
canvas.height = row(3) + square + 90;
fig = sessionFigure(canvas, session.name);

%% One row per measure
% .all is every interval (distribution only); .values is within-bout, and
% .adjacent marks values whose true successor is also in .values.
measures = struct( ...
    'name',     {metrics.noun.interval, 'Inter-stim interval', 'Post-stim latency'}, ...
    'allTime',  {metrics.ipiAllTime_min, metrics.isiAllTime_min, metrics.postStimAllTime_min}, ...
    'all',      {metrics.ipiAll_s, metrics.isiAll_s, metrics.postStimAll_s}, ...
    'time',     {metrics.ipiTime_min, metrics.isiTime_min, metrics.postStimTime_min}, ...
    'values',   {metrics.ipi_s, metrics.isi_s, metrics.postStim_s}, ...
    'adjacent', {metrics.ipiAdjacent, metrics.isiAdjacent, metrics.postStimAdjacent}, ...
    'color',    {palette.behavior, palette.stim, palette.ratio}, ...
    'threshold',{metrics.boutThreshold_s, metrics.boutThreshold_s, metrics.boutThreshold_s});

for m = 1:numel(measures)
    ax = panelAxes(fig, canvas, column(1), row(m), square, square);
    drawSplitHistogram(ax, measures(m), metrics.tEnd_min);

    ax = panelAxes(fig, canvas, column(2), row(m), square, square);
    drawReturnPlot(ax, measures(m));

    ax = panelAxes(fig, canvas, column(3), row(m), square, square);
    drawDescriptors(ax, measures(m), metrics.tEnd_min, options.window_min);

    ax = panelAxes(fig, canvas, column(4), row(m), square, square);
    drawReturnPlot3D(ax, measures(m));

    ax = panelAxes(fig, canvas, column(5), row(m), square, square);
    drawLagProfile(ax, measures(m));
end

%% Save
if options.save
    outDir = options.outputDir;
    if isempty(outDir)
        outDir = session.path;
    end
    saveFigure(fig, outDir, [session.name '_SessionIntervals']);
end

end

%% ------------------------------------------------------------------ panels

function drawSplitHistogram(ax, measure, tEnd_min)
% First half (light) against second half (dark), dashed medians, dotted bout
% threshold.
xName = logAxisLabel(sprintf('%s (s)', measure.name));
if isempty(measure.all)
    emptyPanel(ax, xName, 'Count');
    title(ax, measure.name);
    return
end
early = measure.allTime <= tEnd_min/2;
edges = logHistogramEdges(measure.all);
hold(ax, 'on');

hEarly = histogram(ax, measure.all(early),  edges, 'FaceColor', measure.color.light, ...
    'EdgeColor', 'none', 'FaceAlpha', 0.75);
hLate  = histogram(ax, measure.all(~early), edges, 'FaceColor', measure.color.dark, ...
    'EdgeColor', 'none', 'FaceAlpha', 0.6);
medianLines(ax, distributionMedians(measure.all(early), edges),  measure.color.light * 0.7);
medianLines(ax, distributionMedians(measure.all(~early), edges), measure.color.dark * 0.7);
if ~isempty(measure.threshold)
    xline(ax, measure.threshold, ':', 'Color', [0.2 0.2 0.2], 'LineWidth', 1, ...
        'HandleVisibility', 'off');
end

set(ax, 'XScale', 'log');
xlim(ax, [edges(1) edges(end)]);
ylim(ax, [0 max(ylim(ax))*1.3]); % headroom for the legend
xlabel(ax, xName); ylabel(ax, 'Count');
title(ax, measure.name);
legend(ax, [hEarly hLate], {'First half', 'Second half'}, 'Box', 'off', ...
    'Location', 'northwest', 'FontSize', 8);
styleAxes(ax);
end

function drawReturnPlot(ax, measure)
% Each value against the next, light to dark with session time.
xName = logAxisLabel(sprintf('%s n (s)', measure.name));
yName = logAxisLabel(sprintf('%s n+1 (s)', measure.name));
if numel(measure.values) < 3
    emptyPanel(ax, xName, yName);
    title(ax, 'Return plot');
    return
end
hold(ax, 'on');

pairs = find(measure.adjacent);
scatter(ax, measure.values(pairs), measure.values(pairs + 1), 9, measure.time(pairs + 1), 'filled');
colormap(ax, timeRamp(measure.color));

limits = decadeLimits(measure.values);
plot(ax, limits, limits, '--', 'Color', [0.6 0.6 0.6], 'LineWidth', 1, 'HandleVisibility', 'off');

set(ax, 'XScale', 'log', 'YScale', 'log');
xlim(ax, limits); ylim(ax, limits);
xlabel(ax, xName); ylabel(ax, yName);
title(ax, 'Return plot');
styleAxes(ax);
end

function drawDescriptors(ax, measure, tEnd_min, window_min)
% SD1 and SD2 in a sliding window (left axis) and their ratio (right axis).
% The ratio is scale-free: it moves only when the balance between
% event-to-event jitter and slow drift changes. Dotted line: SD1 = SD2.
palette = dopaPalette();
if numel(measure.values) < 20
    emptyPanel(ax, 'Session time (min)', 'SD, log_{10} units');
    title(ax, 'SD1 and SD2');
    return
end
[t_min, sd1, sd2] = poincareDescriptors(measure.values, measure.time, ...
    measure.adjacent, tEnd_min, window_min=window_min);

yyaxis(ax, 'left');
hold(ax, 'on');
h1 = plot(ax, t_min, sd1, '-', 'Color', measure.color.dark, 'LineWidth', 1.6);
h2 = plot(ax, t_min, sd2, '-', 'Color', measure.color.light, 'LineWidth', 1.6);
ylim(ax, [0 max([sd1; sd2; 0.1])*1.3]);
ylabel(ax, 'SD, log_{10} units');
ax.YAxis(1).Color = measure.color.dark;

yyaxis(ax, 'right');
hold(ax, 'on');
ratio = sd1 ./ sd2;
h3 = plot(ax, t_min, ratio, '-', 'Color', palette.neutral.dark, 'LineWidth', 1.3);
yline(ax, 1, ':', 'Color', palette.neutral.dark, 'LineWidth', 1, 'HandleVisibility', 'off');
ylim(ax, ratioLimits(ratio));
ylabel(ax, 'SD1 / SD2');
ax.YAxis(2).Color = palette.neutral.dark;

xlim(ax, [0 tEnd_min]);
xlabel(ax, 'Session time (min)');
title(ax, 'SD1 and SD2');
legend(ax, [h1 h2 h3], {'SD1', 'SD2', 'SD1 / SD2'}, 'Box', 'off', ...
    'Location', 'northeast', 'FontSize', 8);
styleAxes(ax);
end

function drawReturnPlot3D(ax, measure)
% The return plot with session time as the third axis.
if numel(measure.values) < 3
    emptyPanel(ax, '', '');
    title(ax, 'Return plot over time');
    return
end
pairs = find(measure.adjacent);
scatter3(ax, measure.values(pairs), measure.values(pairs + 1), 60*measure.time(pairs + 1), ...
    7, measure.time(pairs + 1), 'filled');
colormap(ax, timeRamp(measure.color));

limits = decadeLimits(measure.values);
set(ax, 'XScale', 'log', 'YScale', 'log');
xlim(ax, limits); ylim(ax, limits);
xlabel(ax, logAxisLabel('n (s)'));
ylabel(ax, logAxisLabel('n+1 (s)'));
zlabel(ax, 'Session time (s)');
title(ax, 'Return plot over time');
view(ax, -40, 22);
styleAxes(ax);
grid(ax, 'on');
end

function drawLagProfile(ax, measure)
% SD1/SD2 against the delay between paired events. Dotted line: SD1 = SD2;
% a dip below it is a rhythm that repeats at that delay.
palette = dopaPalette();
if numel(measure.values) < 20
    emptyPanel(ax, 'Delay between events', 'SD1 / SD2');
    title(ax, 'SD1 / SD2 by delay');
    return
end
[lags, ratio] = poincareLagProfile(measure.values, measure.adjacent);
if all(isnan(ratio))
    emptyPanel(ax, 'Delay between events', 'SD1 / SD2');
    title(ax, 'SD1 / SD2 by delay');
    return
end
hold(ax, 'on');

yline(ax, 1, ':', 'Color', palette.neutral.dark, 'LineWidth', 1, 'HandleVisibility', 'off');
plot(ax, lags, ratio, '-', 'Color', measure.color.dark, 'LineWidth', 1.4);
scatter(ax, lags, ratio, 30, measure.color.dark, 'filled', ...
    'MarkerEdgeColor', 'k', 'LineWidth', 0.5);

% Stop the axis where the within-bout pairs run out.
lastLag = max([find(~isnan(ratio), 1, 'last'); 5]);
xlim(ax, [0.5, lastLag + 0.5]);
ylim(ax, ratioLimits(ratio));
xlabel(ax, 'Delay between events'); ylabel(ax, 'SD1 / SD2');
title(ax, 'SD1 / SD2 by delay');
styleAxes(ax);
end

%% ------------------------------------------------------------------ helpers

function limits = ratioLimits(ratio)
% Keep 1 in view and pad so a flat series is not drawn as magnified noise.
low  = min([ratio(:); 1]);
high = max([ratio(:); 1]);
pad  = 0.12 * max(high - low, 0.3);
limits = [low - pad, high + pad];
end

function ramp = timeRamp(colorPair)
% Light at the start of the session to dark at the end.
steps = linspace(0, 1, 64)';
ramp = colorPair.light + steps .* (colorPair.dark - colorPair.light);
end
