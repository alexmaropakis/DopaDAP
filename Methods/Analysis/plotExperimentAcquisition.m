function fig = plotExperimentAcquisition(sessions, options)
% plotExperimentAcquisition  How much each mouse pressed, session by session.
%
%   A  lever presses per session against session number (each mouse's own
%      sessions in date order): one line per mouse, with the mean +/- SEM
%      across mice in black wherever at least two mice ran that session
%   C  slope of the cumulative press curve (presses/s, least-squares fit of
%      cumulative count against time) against session number: bar = mean
%      across mice, +/- SEM where at least two mice ran it, each mouse a grey dot
%
% OPTIONS
%   boutThreshold_s - passed to sessionBehavior
%   outputDir, save - where and whether to write Experiment_Acquisition

arguments
    sessions struct
    options.boutThreshold_s double = 2
    options.outputDir (1,:) char = ''
    options.save logical = true
end

animals = unique(string({sessions.animal}), 'stable');
presses = cell(numel(animals), 1);
slopes  = cell(numel(animals), 1);
for a = 1:numel(animals)
    mine = sessions(string({sessions.animal}) == animals(a));
    [~, order] = sort([mine.date]);
    b = arrayfun(@(s) sessionBehavior(s, options.boutThreshold_s), mine(order));
    presses{a} = [b.nLever];
    slopes{a}  = [b.pressSlope];
end

colors = animalColors(numel(animals));
canvas = struct('width', 1420, 'height', 520);
fig = sessionFigure(canvas, '');

%% A: presses per session
ax = panelAxes(fig, canvas, 110, 70, 560, 360);
hold(ax, 'on');
handles = gobjects(numel(animals), 1);
for a = 1:numel(animals)
    handles(a) = plot(ax, 1:numel(presses{a}), presses{a}, '-o', 'Color', colors(a, :), ...
        'MarkerFaceColor', colors(a, :), 'MarkerEdgeColor', 'k', 'MarkerSize', 5, 'LineWidth', 1);
end
nMax = max(cellfun(@numel, presses));
grid = nan(numel(animals), nMax);
for a = 1:numel(animals)
    grid(a, 1:numel(presses{a})) = presses{a};
end
n = sum(~isnan(grid), 1);
shared = find(n >= 2);
mu = mean(grid(:, shared), 1, 'omitnan');
sem = std(grid(:, shared), 0, 1, 'omitnan') ./ sqrt(n(shared));
errorbar(ax, shared, mu, sem, '-k', 'LineWidth', 2, 'CapSize', 6);
xlim(ax, [0.5, nMax + 0.5]);
set(ax, 'XTick', 1:max(1, ceil(nMax / 15)):nMax);
yl = ylim(ax); ylim(ax, [0, yl(2)]);
xlabel(ax, 'Session'); ylabel(ax, 'Lever Presses'); title(ax, 'Presses per Session');
legend(ax, handles, cellstr(animals), 'Location', 'northeast', 'Box', 'off', ...
    'FontSize', 8, 'Interpreter', 'none');
styleAxes(ax);

%% C: slope of the cumulative press curve, per session
ax = panelAxes(fig, canvas, 790, 70, 560, 360);
hold(ax, 'on');
slopeGrid = nan(numel(animals), nMax);
for a = 1:numel(animals)
    slopeGrid(a, 1:numel(slopes{a})) = slopes{a};
end
for k = 1:nMax
    v = slopeGrid(~isnan(slopeGrid(:, k)), k);
    if isempty(v), continue; end
    bar(ax, k, mean(v), 0.6, 'FaceColor', [0.95 0.20 0.60], 'FaceAlpha', 0.5, 'EdgeColor', 'none');
    if numel(v) > 1
        errorbar(ax, k, mean(v), std(v) / sqrt(numel(v)), 'k', 'LineWidth', 1.2, 'CapSize', 5);
    end
    scatter(ax, k + linspace(-0.15, 0.15, numel(v)), v, 20, [0.6 0.6 0.6], 'filled');
end
xlim(ax, [0.4, nMax + 0.6]);
set(ax, 'XTick', 1:max(1, ceil(nMax / 15)):nMax);
xlabel(ax, 'Session'); ylabel(ax, 'Slope (presses/s)'); title(ax, 'Cumulative Press Slope');
styleAxes(ax);

if options.save
    outDir = options.outputDir;
    if isempty(outDir)
        outDir = fileparts(fileparts(sessions(1).path));
    end
    saveFigure(fig, outDir, 'Experiment_Acquisition');
end
end

function colors = animalColors(n)
% One color per mouse, from the DopaDAP hues first.
base = [0.95 0.20 0.60; 0.40 0.75 1.00; 0.30 0.75 0.40; 0.60 0.45 0.80; ...
        0.95 0.60 0.20; 0.20 0.55 0.60; 0.55 0.55 0.58; 0.80 0.30 0.30];
colors = base(mod(0:n-1, size(base, 1)) + 1, :);
end
