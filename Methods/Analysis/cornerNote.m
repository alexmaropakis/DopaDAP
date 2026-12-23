function cornerNote(ax, note, color, corner)
% cornerNote  A small note in a corner of a panel, for the one fact that would
% otherwise need a title: the window a rate was computed over, the times a zoom
% covers, the test behind a comparison.
%
% Drawn on a white background so it stays readable over dense data, in whichever
% corner the panel has free -- a panel with a legend in the top left puts its
% note somewhere else.

arguments
    ax
    note
    color = 'k'
    corner (1,:) char = 'northwest'
end

isEast  = endsWith(corner, 'east');
isSouth = startsWith(corner, 'south');

if isEast
    x = 0.97; alignment = 'right';
else
    x = 0.03; alignment = 'left';
end
if isSouth
    y = 0.03; vertical = 'bottom';
else
    y = 0.97; vertical = 'top';
end

text(ax, x, y, note, 'Units', 'normalized', 'HorizontalAlignment', alignment, ...
    'VerticalAlignment', vertical, 'FontName', 'Helvetica', 'FontSize', 9, ...
    'Color', color, 'BackgroundColor', 'w', 'Margin', 1);

end
