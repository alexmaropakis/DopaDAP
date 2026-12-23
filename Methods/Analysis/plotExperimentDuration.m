function fig = plotExperimentDuration(sessions, options)
% plotExperimentDuration  Behavior across laser pulse durations, laid out as
% the group figure of LeverPress_Group_v2.m.
%
%   Top row     lever presses & laser events, measured pulse duration, then
%               inter-lever interval, post-laser latency, post-laser re-press
%               latency, press duration and press rate: mean +/- SEM, one point
%               per session, or per animal with perAnimal=true (each animal's
%               mean over its sessions at that duration)
%   Bottom row  the same measures as distributions, every event pooled per
%               duration; dashed lines are the means
%
% Measures are defined in sessionBehavior.
%
% OPTIONS
%   boutThreshold_s - interval cutoff (2 s, as in the original)
%   perAnimal       - one point per animal instead of per session; written
%                     as Experiment_ByPulseDuration_PerAnimal
%   outputDir, save - where and whether to write the figure

arguments
    sessions struct
    options.boutThreshold_s double = 2
    options.perAnimal logical = false
    options.outputDir (1,:) char = ''
    options.save logical = true
end

data = arrayfun(@(s) sessionBehavior(s, options.boutThreshold_s), sessions);
duration = arrayfun(@(s) valueOr(s.params.pulseDuration_ms), sessions);
animal = string({sessions.animal});
keep = ~isnan(duration) & [data.nLaser] > 0;
data = data(keep); duration = duration(keep); animal = animal(keep);
if isempty(data)
    warning('plotExperimentDuration: no session has a pulse duration.');
    fig = gobjects(1);
    return
end

durations = unique(duration);
colors = durationColor(durations);
labels = arrayfun(@(d) sprintf('%g ms', d), durations, 'UniformOutput', false);
palette = dopaPalette();
if options.perAnimal
    groupOf = @(field) arrayfun(@(d) animalMeans([data(duration == d).(field)], animal(duration == d)), ...
        durations, 'UniformOutput', false);
else
    groupOf = @(field) arrayfun(@(d) [data(duration == d).(field)]', durations, 'UniformOutput', false);
end

%% Layout, in pixels
w = 300; h = 330; gx = 140; left = 110; top = 90;
x = left + [0, (1:6) * (w + gx) + 60];   % the counts panel is 60 px wider
histW = 460; histTop = top + h + 190;
hx = left + (0:3) * (histW + 180);
canvas.width = x(7) + w + 60;
canvas.height = histTop + h + 90;
fig = sessionFigure(canvas, '');

%% Top row
ax = panelAxes(fig, canvas, x(1), top, w + 60, h);
drawCounts(ax, groupOf('nLever'), groupOf('nLaser'), labels, palette);
xlabel(ax, 'Laser Pulse Duration');

ax = panelAxes(fig, canvas, x(2), top, w, h);
barScatter(ax, groupOf('pulse_ms'), repmat(palette.gap.dark, numel(durations), 1), labels);
ylabel(ax, 'Mean Pulse Duration (ms)'); title(ax, {'Measured', 'Pulse Duration'});

bars = { ...
    'ili_s',            'Mean ILI (s)',             'Inter-Lever Interval'
    'iliPost_s',        'Mean ILI_{post} (s)',      'Post-Laser Latency'
    'repress_ms',       'Mean Latency (ms)',        {'Post-Laser', 'Re-Press Latency'}
    'pressDuration_ms', 'Mean Press Duration (ms)', 'Press Duration'
    'pressRate',        'Press Rate (presses/s)',   'Press Rate'};
for b = 1:size(bars, 1)
    ax = panelAxes(fig, canvas, x(b + 2), top, w, h);
    barScatter(ax, groupOf(bars{b, 1}), colors, labels);
    ylabel(ax, bars{b, 2}); title(ax, bars{b, 3});
    if b == 3
        xlabel(ax, 'Laser Pulse Duration'); % one shared label under the middle
    end
end

%% Bottom row
hists = { ...
    'iliEvents_ms',      100, 'ILI (ms)',                                  'Inter-Lever Interval'
    'iliPostEvents_ms',  100, 'ILI_{post} (ms)',                           'Post-Laser Press Latency'
    'pressDurEvents_ms',  50, 'Press Duration (ms)',                       'Press Duration'
    'repressEvents_ms',  100, 'Laser Offset \rightarrow Lever Onset (ms)', 'Post-Laser Re-Press Latency'};
for k = 1:size(hists, 1)
    events = arrayfun(@(d) vertcat(data(duration == d).(hists{k, 1})), durations, 'UniformOutput', false);
    ax = panelAxes(fig, canvas, hx(k), histTop, histW, h);
    handles = drawHistogram(ax, events, hists{k, 2}, colors);
    xlabel(ax, hists{k, 3}); title(ax, hists{k, 4});
    shown = isgraphics(handles);
    if k == 1
        ylabel(ax, 'Probability');
        legend(ax, handles(shown), labels(shown), 'Box', 'off', 'FontSize', 8);
    elseif k == size(hists, 1)
        means = cellfun(@mean, events(shown));
        legend(ax, handles(shown), string(labels(shown)) + "  \mu=" + round(means) + " ms", ...
            'Box', 'off', 'FontSize', 8);
    end
end

%% Save
if options.save
    outDir = options.outputDir;
    if isempty(outDir)
        outDir = fileparts(fileparts(sessions(1).path));
    end
    name = 'Experiment_ByPulseDuration';
    if options.perAnimal
        name = [name '_PerAnimal'];
    end
    saveFigure(fig, outDir, name);
end
end

%% ------------------------------------------------------------------ panels

function drawCounts(ax, lever, laser, labels, palette)
% Lever presses and laser events per session, side by side per duration.
hold(ax, 'on');
groups = {lever, laser};
clrs = [palette.behavior.dark; palette.stim.dark];
offs = [-0.15 0.15];
h = gobjects(1, 2);
for m = 1:2
    for c = 1:numel(labels)
        v = groups{m}{c};
        if isempty(v), continue; end
        h(m) = bar(ax, c + offs(m), mean(v), 0.3, 'FaceColor', clrs(m, :), 'FaceAlpha', 0.5, ...
            'EdgeColor', 'none');
        if numel(v) > 1
            errorbar(ax, c + offs(m), mean(v), std(v) / sqrt(numel(v)), 'k', 'LineWidth', 1.2, 'CapSize', 6);
        end
        scatter(ax, c + offs(m) + linspace(-0.04, 0.04, numel(v))', v, 35, clrs(m, :), 'filled', ...
            'MarkerEdgeColor', 'k', 'LineWidth', 0.5);
    end
end
xlim(ax, [0.4, numel(labels) + 0.6]);
set(ax, 'XTick', 1:numel(labels), 'XTickLabel', labels);
yl = ylim(ax);
ylim(ax, [0, yl(2) * 1.25]); % room for the legend
legend(ax, h, {'Lever Presses', 'Laser Events'}, 'Location', 'northeast', 'Box', 'off', 'FontSize', 8);
ylabel(ax, 'Counts'); title(ax, 'Lever Presses & Laser Events');
styleAxes(ax);
end

function handles = drawHistogram(ax, events, binWidth, colors)
% Each group's events as probability, overlaid, with its mean dashed. The x
% axis stops at the pooled 99th percentile so a rare long tail cannot squash
% the rest (the means still include it).
hold(ax, 'on');
handles = gobjects(1, numel(events));
for c = 1:numel(events)
    v = events{c}(events{c} > 0);
    if numel(v) < 5, continue; end
    handles(c) = histogram(ax, v, 'BinWidth', binWidth, 'Normalization', 'probability', ...
        'FaceColor', colors(c, :), 'FaceAlpha', 0.5, 'EdgeColor', 'none');
    xline(ax, mean(v), '--', 'Color', colors(c, :), 'LineWidth', 1.5);
end
pooled = vertcat(events{:});
if ~isempty(pooled)
    xlim(ax, [0, binWidth * ceil(prctile(pooled, 99) / binWidth)]);
end
styleAxes(ax);
end

function means = animalMeans(values, animals)
% One value per animal: the mean of its sessions, ignoring NaN sessions.
means = arrayfun(@(a) mean(values(animals == a), 'omitnan'), unique(animals))';
means = means(~isnan(means));
end

function v = valueOr(v)
if isempty(v), v = NaN; end
end
