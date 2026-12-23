function [selection, analyses, canceled] = inputSessionParams(sessionList, analysisNames)
% inputSessionParams  The pipeline's only dialog: one column per session
% giving its behavior paradigm, the stim type(s) it used and whether to
% process it again, plus the analyses to run once they are all loaded.
%
% Everything else -- animal, date, power, pulse duration, delay -- comes from
% the filename via parseSessionName and is shown read-only at the top of each
% column, so a misnamed session is obvious before anything is processed. The
% paradigm and the stim boxes start from what the filename and the animal's
% cohort imply (defaultStimType); a session whose name carries no stim tokens
% starts with everything unchecked, i.e. baseline.
%
% Reprocess is off by default, and off means REUSE: a session that already has
% a <session>_processed.mat is read back out of it, so re-running an analysis
% costs nothing. Ticking it is also what makes a changed paradigm or stim
% selection take effect, since a saved session keeps the settings it was saved
% with.
%
% Sessions scroll sideways when more are picked than fit on screen.
%
% INPUTS
%   sessionList   - cell array of session folders (from uipickfiles)
%   analysisNames - analyses offered at the bottom of the dialog
%
% OUTPUTS
%   selection - 1xN struct array: .paradigm, .reprocess, one per stim type
%   analyses  - the analysis names that were ticked
%   canceled  - true if the dialog was dismissed (Cancel, Escape, or the X)

arguments
    sessionList cell
    analysisNames cell = {'plotSession','plotAnimal','plotExperiment'}
end

map        = sessionChannelMap();
paradigms  = fieldnames(map.behavior)';
stimTypes  = fieldnames(map.opto)';
nSessions  = numel(sessionList);
rowLabels  = [{'Session','paradigm'}, stimTypes, {'reprocess'}];

%% Geometry
rowHeight   = 30;
labelWidth  = 95;
columnWidth = 220;
gridHeight  = numel(rowLabels) * rowHeight;

screen        = get(groot, 'ScreenSize');
scrollWidth   = nSessions * columnWidth;
viewportWidth = min(scrollWidth, screen(3) - labelWidth - 120);
needsScroll   = scrollWidth > viewportWidth;

figWidth  = max(labelWidth + viewportWidth + 50, 560); % room for the analysis row
figHeight = gridHeight + 210 + needsScroll * 20;
viewportY = 135 + needsScroll * 20;

%% Figure, styled to match the file picker it follows
gray = [220 220 220]/255;
fig = figure('Position', [0 0 figWidth figHeight], 'Name', 'Session parameters', ...
    'NumberTitle', 'off', 'IntegerHandle', 'off', 'MenuBar', 'none', 'ToolBar', 'none', ...
    'WindowStyle', 'modal', 'Resize', 'off', 'Color', gray, 'Visible', 'off');

% Same platform fonts uipickfiles uses, so the two dialogs read as one program.
if ismac
    set(fig, 'DefaultUIControlFontName', 'Lucida Grande', 'DefaultUIControlFontSize', 13);
    smallFont = 11;
elseif ispc
    set(fig, 'DefaultUIControlFontName', 'Segoe UI', 'DefaultUIControlFontSize', 9);
    smallFont = 8;
else
    set(fig, 'DefaultUIControlFontName', 'Dialog');
    smallFont = get(fig, 'DefaultUIControlFontSize') - 2;
end
set(fig, 'DefaultUIControlBackgroundColor', gray);
movegui(fig, 'center');

uicontrol(fig, 'Style', 'text', 'String', 'Sessions', 'HorizontalAlignment', 'left', ...
    'Position', [10, viewportY + gridHeight + 2, 200, 18]);

%% Row labels, down the left-hand side
for r = 1:numel(rowLabels)
    uicontrol(fig, 'Style', 'text', 'String', rowLabels{r}, 'HorizontalAlignment', 'right', ...
        'Position', [10, viewportY + gridHeight - r*rowHeight, labelWidth, 20]);
end

%% One column of controls per session, inside a panel that scrolls sideways
viewport = uipanel(fig, 'Units', 'pixels', 'BorderType', 'none', 'BackgroundColor', gray, ...
    'Position', [labelWidth + 20, viewportY, viewportWidth, gridHeight]);
scroller = uipanel(viewport, 'Units', 'pixels', 'BorderType', 'none', 'BackgroundColor', gray, ...
    'Position', [0, 0, scrollWidth, gridHeight]);

hParadigm = gobjects(nSessions, 1);
hStim     = gobjects(nSessions, numel(stimTypes));
hReprocess = gobjects(nSessions, 1);

for s = 1:nSessions
    [~, sessionName] = fileparts(sessionList{s});
    info = parseSessionName(sessionName);
    x = (s-1) * columnWidth;

    uicontrol(scroller, 'Style', 'edit', 'Enable', 'inactive', 'FontSize', smallFont, ...
        'String', sprintf(' %s  %s  %s', info.animal, info.dateStr, stimSummary(info)), ...
        'TooltipString', sessionName, 'HorizontalAlignment', 'left', 'BackgroundColor', 'w', ...
        'Position', [x, gridHeight - rowHeight, columnWidth - 10, 24]);

    paradigmIdx = find(strcmpi(paradigms, info.paradigm), 1);
    if isempty(paradigmIdx); paradigmIdx = 1; end
    hParadigm(s) = uicontrol(scroller, 'Style', 'popupmenu', 'String', paradigms, ...
        'Value', paradigmIdx, 'BackgroundColor', 'w', ...
        'Position', [x, gridHeight - 2*rowHeight, columnWidth - 10, 24]);

    for i = 1:numel(stimTypes)
        hStim(s,i) = uicontrol(scroller, 'Style', 'checkbox', ...
            'Value', strcmp(stimTypes{i}, defaultStimType(info)), ...
            'Position', [x + 6, gridHeight - (i+2)*rowHeight, columnWidth - 10, 22]);
    end

    hReprocess(s) = uicontrol(scroller, 'Style', 'checkbox', ...
        'Position', [x + 6, gridHeight - numel(rowLabels)*rowHeight, columnWidth - 10, 22]);
end

if needsScroll
    uicontrol(fig, 'Style', 'slider', 'Min', 0, 'Max', scrollWidth - viewportWidth, 'Value', 0, ...
        'SliderStep', min([columnWidth, 3*columnWidth] / (scrollWidth - viewportWidth), 1), ...
        'Position', [labelWidth + 20, viewportY - 22, viewportWidth, 16], ...
        'Callback', @(src,~) set(scroller, 'Position', ...
            [-get(src,'Value'), 0, scrollWidth, gridHeight]));
end

%% Analyses to run, shared by every session
uicontrol(fig, 'Style', 'frame', 'Position', [10, 55, figWidth - 20, 52]);
uicontrol(fig, 'Style', 'text', 'String', 'Analysis', 'HorizontalAlignment', 'left', ...
    'Position', [16, 109, 200, 18]);
hAnalysis = gobjects(numel(analysisNames), 1);
for a = 1:numel(analysisNames)
    hAnalysis(a) = uicontrol(fig, 'Style', 'checkbox', 'String', analysisNames{a}, ...
        'Value', a == 1, 'Position', [22 + (a-1)*175, 68, 170, 24]);
end

%% Buttons
uicontrol(fig, 'Style', 'pushbutton', 'String', 'Apply first to all', 'FontSize', smallFont, ...
    'Position', [10, 15, 140, 30], ...
    'Callback', @(~,~) applyFirstSession(hParadigm, hStim, hReprocess));
uicontrol(fig, 'Style', 'pushbutton', 'String', 'Cancel', ...
    'Position', [figWidth - 185, 15, 80, 30], 'Callback', @(~,~) finish(fig, true));
uicontrol(fig, 'Style', 'pushbutton', 'String', 'Done', ...
    'Position', [figWidth - 95, 15, 80, 30], 'Callback', @(~,~) finish(fig, false));

% Closing the window with its X, or pressing Escape, means Cancel; Enter is Done.
set(fig, 'CloseRequestFcn', @(~,~) finish(fig, true), 'KeyPressFcn', @(~,event) keyPress(fig, event));
setappdata(fig, 'canceled', true);
set(fig, 'Visible', 'on');
uiwait(fig);

%% Read the controls back out
canceled = ~isvalid(fig) || getappdata(fig, 'canceled');
if canceled
    if isvalid(fig); delete(fig); end
    selection = struct([]);
    analyses  = {};
    return
end

selection = struct('paradigm', paradigms(controlValues(hParadigm)), ...
    'reprocess', num2cell(logical(controlValues(hReprocess))));
for i = 1:numel(stimTypes)
    flags = num2cell(logical(controlValues(hStim(:,i))));
    [selection.(stimTypes{i})] = flags{:};
end
analyses = analysisNames(logical(controlValues(hAnalysis)));

delete(fig);

end

function values = controlValues(handles)
% Values of a column of controls as a row vector -- get() returns a bare
% number rather than a cell when there is only one session selected.
values = get(handles, 'Value');
if ~iscell(values); values = {values}; end
values = reshape(cell2mat(values), 1, []);
end

function keyPress(fig, event)
switch event.Key
    case 'escape'; finish(fig, true);
    case 'return'; finish(fig, false);
end
end

function finish(fig, canceled)
setappdata(fig, 'canceled', canceled);
uiresume(fig);
end

function applyFirstSession(hParadigm, hStim, hReprocess)
% Sessions in one batch usually share a paradigm and stim, so let the first
% column stand in for the rest instead of setting every one by hand.
set(hParadigm(2:end), 'Value', get(hParadigm(1), 'Value'));
set(hReprocess(2:end), 'Value', get(hReprocess(1), 'Value'));
for i = 1:size(hStim, 2)
    set(hStim(2:end,i), 'Value', get(hStim(1,i), 'Value'));
end
end

function label = stimSummary(info)
% The stim settings the filename specified, for the read-only row.
parts = stimSettings(info);
if isempty(parts)
    label = '(no stim in filename)';
else
    label = strjoin(parts, ', ');
end
end
