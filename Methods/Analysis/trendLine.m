function trendLine(ax, x, y, color)
% trendLine  The least-squares line through y against x, drawn over the data
% range. On a log y axis the fit is made to log10(y), so the line is straight
% on the axis it is drawn on.

x = x(:); y = y(:);
onLog = strcmp(ax.YScale, 'log');
if onLog
    y = log10(y);
end
ok = ~isnan(x) & isfinite(y);
x = x(ok); y = y(ok);
if numel(x) < 3 || range(x) == 0
    return
end
fit  = polyfit(x, y, 1);
xFit = [min(x), max(x)];
yFit = polyval(fit, xFit);
if onLog
    yFit = 10.^yFit;
end
plot(ax, xFit, yFit, '-', 'Color', color, 'LineWidth', 1.5, 'HandleVisibility', 'off');
end
