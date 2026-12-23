function ax = panelAxes(fig, canvas, x, y, width, height)
% panelAxes  Place one panel by its pixel size, measured from the top-left of
% the figure, so a panel meant to be square is square rather than however wide
% its column happened to be.
%
% canvas is a struct with .width and .height in the same pixel units.

ax = axes(fig, 'Units', 'normalized', 'Position', ...
    [x/canvas.width, 1 - (y + height)/canvas.height, width/canvas.width, height/canvas.height]);
set(ax, 'FontName', 'Helvetica', 'FontSize', 10);

end
