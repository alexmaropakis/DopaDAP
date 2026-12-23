function barScatter(ax, values, colors, labels)
% barScatter  The bar style every summary panel uses (LeverPress_Group_v2):
% a half-tone bar at the mean, a black SEM bar, and every value as a point.
%
%   values - cell array, one vector per group
%   colors - one RGB row per group
%   labels - one tick label per group

hold(ax, 'on');
for c = 1:numel(values)
    v = values{c}(~isnan(values{c}));
    if isempty(v), continue; end
    mu = mean(v);
    bar(ax, c, mu, 0.5, 'FaceColor', colors(c, :), 'FaceAlpha', 0.5, 'EdgeColor', 'none');
    if numel(v) > 1
        errorbar(ax, c, mu, std(v) / sqrt(numel(v)), 'k', 'LineWidth', 1.5, 'CapSize', 8);
    end
    spread = linspace(-0.09, 0.09, numel(v))';
    scatter(ax, c + spread, v(:), 50, colors(c, :), 'filled', ...
        'MarkerEdgeColor', 'k', 'LineWidth', 0.5);
end
xlim(ax, [0.4, numel(values) + 0.6]);
set(ax, 'XTick', 1:numel(values), 'XTickLabel', labels, 'XTickLabelRotation', 0);
yl = ylim(ax);
ylim(ax, [min(0, yl(1)), yl(2)]);
styleAxes(ax);
end
