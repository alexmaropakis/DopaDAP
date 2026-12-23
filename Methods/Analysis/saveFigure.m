function saveFigure(fig, outDir, baseName, options)
% saveFigure  Save one figure as both a PDF and a PNG in outDir, creating the
% folder if needed. Each export is wrapped on its own: a failure in one should
% cost at most the other, never the analysis that was running.
%
% Three things here exist to keep the two files identical:
%   - the page is exactly the figure, with no margin added. A page margin
%     lands on the PDF but not on the PNG.
%   - the page size comes from fig.UserData.printSize_in, not the window. A
%     figure asked to be bigger than the display gets clamped to it, and
%     printing at that size squashes every panel.
%   - both formats go through the vector renderer. The raster renderer lays
%     text out to its own metrics, so a PNG printed that way does not match.
%
% exportgraphics is not used: it crops to a bounding box that regularly misses
% titles and outside legends, which is what was clipping these figures.

arguments
    fig
    outDir (1,:) char
    baseName (1,:) char
    options.resolution double = 300
end

if isempty(fig) || ~isvalid(fig)
    warning('saveFigure: figure for "%s" is invalid -- not saved.', baseName);
    return
end
if ~isfolder(outDir)
    mkdir(outDir);
end

basePath = fullfile(outDir, baseName);
drawnow; % make sure the figure is fully rendered before printing

if isstruct(fig.UserData) && isfield(fig.UserData, 'printSize_in')
    figureSize = fig.UserData.printSize_in;
else
    figureUnits = get(fig, 'Units');
    set(fig, 'Units', 'inches');
    figureSize = get(fig, 'Position');
    figureSize = figureSize(3:4);
    set(fig, 'Units', figureUnits);
end
set(fig, 'PaperUnits', 'inches', 'PaperSize', figureSize, ...
    'PaperPosition', [0, 0, figureSize], 'PaperPositionMode', 'manual');

try
    print(fig, [basePath '.pdf'], '-dpdf', '-vector');
catch ME
    warning('saveFigure: %s.pdf failed (%s).', baseName, ME.message);
end

if isvalid(fig)
    try
        print(fig, [basePath '.png'], '-dpng', '-vector', sprintf('-r%d', options.resolution));
    catch ME
        warning('saveFigure: %s.png failed (%s).', baseName, ME.message);
    end
end

end
