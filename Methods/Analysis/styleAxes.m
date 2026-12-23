function styleAxes(ax)
% styleAxes  The one look every panel shares: white, ticks out, no box,
% plain 9/10/11 pt Helvetica, no exponent on linear axes.

set(ax, 'Box', 'off', 'TickDir', 'out', 'Color', 'w', ...
    'FontName', 'Helvetica', 'FontSize', 9, 'LineWidth', 0.8);
ax.XLabel.FontSize = 10;
ax.YLabel.FontSize = 10;
ax.Title.FontSize = 11;
ax.Title.FontWeight = 'normal';

for ruler = [ax.XAxis(:); ax.YAxis(:)]'
    if strcmp(ruler.Scale, 'linear')
        ruler.Exponent = 0;
    end
end

end
