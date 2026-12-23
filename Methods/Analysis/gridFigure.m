function [fig, axes, canvas] = gridFigure(titleText, n, width, height, options)
% gridFigure  A one-line title over a 3-column grid of equal panels, the layout
% every multi-measure figure uses.

arguments
    titleText
    n double
    width double = 300
    height double = 300
    options.legendRoom double = 0   % extra pixels on the right for a legend
    options.bottom double = 110     % room under the last row for tick labels
end

left = 110; top = 80; gutterX = 140;
gutterY = 150 + options.bottom - 110; % tall tick labels need the same room between rows
rows = ceil(n / 3);
canvas.width  = left + 3 * width + 2 * gutterX + 60 + options.legendRoom;
canvas.height = top + rows * height + (rows - 1) * gutterY + options.bottom;
fig = sessionFigure(canvas, titleText);
axes = gobjects(n, 1);
for k = 1:n
    axes(k) = panelAxes(fig, canvas, left + mod(k-1, 3) * (width + gutterX), ...
        top + floor((k-1) / 3) * (height + gutterY), width, height);
end
end
