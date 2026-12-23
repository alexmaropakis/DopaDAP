function fig = plotExperimentCriterion(report, options)
% plotExperimentCriterion  The bout threshold, checked against the cohort it is
% applied to: the pooled inter-response times, their log-survivor curve with
% the two-exponential fit (boutCriterion), and each animal's own criterion.
%
% IRT here is onset to onset, the bout-literature convention, NOT the
% offset-to-onset interval the session figures plot.
%
% INPUT
%   report - from plotExperiment: .irt_s .fit .modes_s .trough_s
%            .perAnimalCriterion_s .animals .boutThreshold_s
%
% OPTIONS
%   outputDir - where the figure is written
%   save      - write the figure to disk

arguments
    report struct
    options.outputDir (1,:) char = ''
    options.save logical = true
end

palette = dopaPalette();
if numel(report.irt_s) < 50
    fig = gobjects(1);
    return
end

%% Layout
square = 430;
left = 110; top = 110; gutterX = 170;
column = left + (0:2) * (square + gutterX);

canvas.width  = column(3) + square + 50;
canvas.height = top + square + 130;
fig = sessionFigure(canvas, 'Bout Criterion');

ax = panelAxes(fig, canvas, column(1), top, square, square);
drawPooledIRT(ax, report, palette);

ax = panelAxes(fig, canvas, column(2), top, square, square);
drawSurvivor(ax, report, palette);

ax = panelAxes(fig, canvas, column(3), top, square, square);
drawPerAnimal(ax, report, palette);

%% Save
if options.save
    saveFigure(fig, options.outputDir, 'Experiment_BoutCriterion');
end

end

%% ------------------------------------------------------------------ panels

function drawPooledIRT(ax, report, palette)
% The pooled distribution; the threshold should sit in the dip between modes.
edges = logHistogramEdges(report.irt_s);
hold(ax, 'on');
histogram(ax, report.irt_s, edges, 'FaceColor', palette.behavior.dark, 'EdgeColor', 'none');

entries = gobjects(0);
labels = {};
if ~isempty(report.trough_s)
    for t = report.trough_s
        xline(ax, t, '-', 'Color', palette.gap.dark, 'LineWidth', 1, 'HandleVisibility', 'off');
    end
    entries(end+1) = plot(ax, NaN, NaN, '-', 'Color', palette.gap.dark, 'LineWidth', 1);
    labels{end+1} = 'Dip';
end
entries(end+1) = thresholdLine(ax, report.boutThreshold_s, @xline);
labels{end+1} = 'Threshold';
xline(ax, report.fit.criterion_s, ':', 'Color', palette.ratio.dark, 'LineWidth', 1.6, ...
    'HandleVisibility', 'off');
entries(end+1) = plot(ax, NaN, NaN, ':', 'Color', palette.ratio.dark, 'LineWidth', 1.6);
labels{end+1} = 'Fitted criterion';

set(ax, 'XScale', 'log');
xlim(ax, [edges(1) edges(end)]);
ylim(ax, [0 max(ylim(ax))*1.3]);
xlabel(ax, logAxisLabel('Inter-response time (s)')); ylabel(ax, 'Count');
title(ax, 'Inter-response times');
legend(ax, entries, labels, 'Box', 'off', 'Location', 'northwest', 'FontSize', 8);
styleAxes(ax);
end

function drawSurvivor(ax, report, palette)
% ln P(IRT > t): one process is a straight line, two give a broken stick.
hold(ax, 'on');
survival = report.fit.survival;
entries = plot(ax, survival.t, log(survival.fraction), '-', 'Color', palette.behavior.dark, ...
    'LineWidth', 1.6);
labels = {'Pooled'};
if ~isempty(report.fit.model)
    entries(end+1) = plot(ax, survival.t, log(report.fit.model), '-', ...
        'Color', palette.ratio.dark, 'LineWidth', 1.4);
    labels{end+1} = 'Two-exponential fit';
end
entries(end+1) = thresholdLine(ax, report.boutThreshold_s, @xline);
labels{end+1} = 'Threshold';

set(ax, 'XScale', 'log');
xlim(ax, decadeLimits(report.irt_s));
xlabel(ax, logAxisLabel('Inter-response time (s)'));
ylabel(ax, 'ln P(IRT > t)');
title(ax, 'Log-survivor');
legend(ax, entries, labels, 'Box', 'off', 'Location', 'southwest', 'FontSize', 8);
styleAxes(ax);
end

function drawPerAnimal(ax, report, palette)
% Each animal's own fitted criterion against the shared threshold (dashed).
criteria = report.perAnimalCriterion_s;
ok = ~isnan(criteria);
if ~any(ok)
    emptyPanel(ax, 'Animal', 'Fitted criterion (s)');
    title(ax, 'Criterion per animal');
    return
end
hold(ax, 'on');

plot(ax, find(ok), criteria(ok), 'o', 'MarkerSize', 8, ...
    'MarkerFaceColor', palette.behavior.dark, 'MarkerEdgeColor', 'k', 'LineWidth', 0.5);
thresholdLine(ax, report.boutThreshold_s, @yline);

xlim(ax, [0.4, numel(criteria) + 0.6]);
set(ax, 'YScale', 'log');
% Keep the threshold off the axis floor so above/below stays readable.
span = [min([criteria(ok); report.boutThreshold_s]), ...
        max([criteria(ok); report.boutThreshold_s])];
ylim(ax, [span(1)*0.6, span(2)*1.6]);
yticks(ax, [0.5 1 2 5 10 20 50]); yticklabels(ax, {"0.5", "1", "2", "5", "10", "20", "50"});
xticks(ax, 1:numel(criteria)); xticklabels(ax, cellstr(report.animals));
xtickangle(ax, 25);
set(ax, 'TickLabelInterpreter', 'none'); % underscores in animal names
ylabel(ax, 'Fitted criterion (s)');
title(ax, 'Criterion per animal');
styleAxes(ax);
end

%% ------------------------------------------------------------------ helpers

function entry = thresholdLine(ax, threshold_s, lineFunction)
% The threshold in use, drawn the same in every panel, plus a legend proxy.
style = {'Color', [0.15 0.15 0.15], 'LineWidth', 1.6};
lineFunction(ax, threshold_s, '--', style{:}, 'HandleVisibility', 'off');
entry = plot(ax, NaN, NaN, '--', style{:});
end
