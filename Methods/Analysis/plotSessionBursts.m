function fig = plotSessionBursts(session, metrics, options)
% plotSessionBursts  The third session figure: how much of the pressing came
% in bursts, and how big those bursts were.
%
% A burst is two or more presses closer together than the burst threshold
% (sessionMetrics, 0.5 s by default). Burst fraction is the share of all
% presses inside one.
%   left   burst fraction in a sliding window across the session
%   right  presses per burst
%
% Behavior only: two stim pulses cannot fall closer together than one pulse
% is long, so stim bursts do not occur.
%
% INPUTS
%   session - as returned by loadSession.m
%   metrics - from sessionMetrics; computed here if not given
%
% OPTIONS
%   burstWindow_min - width of the sliding window
%   outputDir       - defaults to the session's own folder
%   save            - write the figure to disk

arguments
    session struct
    metrics struct = sessionMetrics(session)
    options.burstWindow_min double = 5
    options.outputDir (1,:) char = ''
    options.save logical = true
end

palette = dopaPalette();
if isempty(metrics.behaviorChannels)
    fig = gobjects(1);
    return
end

%% Layout
square = 360;
left = 110; top = 90; gutterX = 150;
column = left + (0:1) * (square + gutterX);

canvas.width  = column(2) + square + 40;
canvas.height = top + square + 90;
fig = sessionFigure(canvas, session.name);

ax = panelAxes(fig, canvas, column(1), top, square, square);
drawBurstFraction(ax, metrics, palette, options.burstWindow_min);

ax = panelAxes(fig, canvas, column(2), top, square, square);
drawBurstSizes(ax, metrics, palette);

%% Save
if options.save
    outDir = options.outputDir;
    if isempty(outDir)
        outDir = session.path;
    end
    saveFigure(fig, outDir, [session.name '_SessionBursts']);
end

end

%% ------------------------------------------------------------------ panels

function drawBurstFraction(ax, metrics, palette, burstWindow_min)
% 1: every press in the window came in a burst.
[t_min, pressShare] = windowedShare(metrics.behavior.onset/60, metrics.inBurst, ...
    metrics.tEnd_min, burstWindow_min);
plot(ax, t_min, pressShare, '-', 'Color', palette.behavior.dark, 'LineWidth', 1.6);

xlim(ax, [0 metrics.tEnd_min]); ylim(ax, [0 1.05]);
xlabel(ax, 'Session time (min)'); ylabel(ax, 'Burst fraction');
title(ax, 'Burst fraction');
styleAxes(ax);
end

function drawBurstSizes(ax, metrics, palette)
% Presses per burst; the axis starts at 2, the smallest burst.
sizes = metrics.burstSizes;
if isempty(sizes)
    emptyPanel(ax, 'Presses per burst', 'Bursts');
    title(ax, 'Burst size');
    return
end
edges = 1.5 : 1 : max(max(sizes) + 1.5, 4.5);
histogram(ax, sizes, edges, 'FaceColor', palette.behavior.dark, 'EdgeColor', 'none');

xlim(ax, [edges(1) edges(end)]);
xlabel(ax, 'Presses per burst'); ylabel(ax, 'Bursts');
title(ax, 'Burst size');
styleAxes(ax);
end
