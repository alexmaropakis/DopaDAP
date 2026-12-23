function fig = sessionFigure(canvas, titleText)
% sessionFigure  A figure sized to a pixel layout, titled, and safe to print.
%
% Built at exactly the size it will be printed at, and built INVISIBLE. A
% visible figure cannot be larger than the display, so on a smaller screen
% MATLAB clamps it -- and then the PDF and PNG disagree, because the vector
% export scales from the clamped window while the raster export works from the
% paper size. Off-screen the figure keeps its full size and the two match.
%
% The figures are still returned, so any of them can be brought up with
% set(fig, 'Visible', 'on').

arguments
    canvas struct
    titleText = ''   % char, or a cellstr for a title on more than one line
end

fig = figure('Color', 'w', 'Units', 'pixels', 'Visible', 'off', ...
    'Position', [40, 40, canvas.width, canvas.height]);
fig.UserData.printSize_in = [canvas.width, canvas.height] / 150;

if ~isempty(titleText)
    lines = max(numel(string(titleText)), 1);
    annotation(fig, 'textbox', [0, 1 - (20 + 22*lines)/canvas.height, 1, 22*lines/canvas.height], ...
        'String', titleText, 'FontName', 'Helvetica', 'FontSize', 12, 'EdgeColor', 'none', ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', 'Interpreter', 'none');
end

end
