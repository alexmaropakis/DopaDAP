function eventTicks(ax, x, yLow, yHigh, color, width)
% eventTicks  A column of vertical ticks drawn as ONE line object with gaps at
% the NaNs, rather than one object per event: a few thousand separate objects
% is what makes a vector PDF enormous and slow to open, and it is the same
% picture either way.
%
% yLow and yHigh are scalars for a single band, or one value per tick for a
% raster with a row per event.

arguments
    ax
    x double
    yLow double
    yHigh double
    color
    width double = 0.7
end

x = x(:)';
if isempty(x)
    return
end
low  = reshape(yLow,  1, []) .* ones(1, numel(x));
high = reshape(yHigh, 1, []) .* ones(1, numel(x));

xs = [x; x; nan(1, numel(x))];
ys = [low; high; nan(1, numel(x))];
plot(ax, xs(:), ys(:), 'Color', color, 'LineWidth', width, 'HandleVisibility', 'off');

end
