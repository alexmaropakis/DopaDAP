function emptyPanel(ax, xName, yName)
% emptyPanel  A labelled but empty panel, for a session that has nothing to
% put in it -- a baseline session has no stim intervals to plot, and an empty
% frame says that more clearly than a missing panel does.

text(ax, 0.5, 0.5, 'no events', 'Units', 'normalized', 'HorizontalAlignment', 'center', ...
    'FontName', 'Helvetica', 'FontSize', 10, 'Color', [0.55 0.55 0.55]);
xticks(ax, []); yticks(ax, []);
xlabel(ax, xName); ylabel(ax, yName);
styleAxes(ax);

end
