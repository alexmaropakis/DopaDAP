function analyzeSessions(sessionpath, options)
% analyzeSessions  Run paradigm-aware event extraction for one session and
% produce a basic behavior/opto summary.
%
% analyzeSessions(sessionpath, options)
%
% Internally builds the `session` struct and `thisSessionParams` struct
% that extractPlexonEvents.m expects, calls it to get the labeled event
% table, then (optionally) plots a quick summary.
%
% INPUTS
%   sessionpath - path to the session (folder OR the .mat file directly,
%                 same as loadSessions.m -- resolved to a folder internally)
%
% NAME-VALUE OPTIONS
%   'task'             - 'lever' or 'licking' (matches taskOptions in
%                         loadSessionData.m; converted to the numeric
%                         paradigm extractPlexonEvents expects)
%   'redLED'/'blueLED'/'redLaser'/'blueLaser' - logical, whether that opto
%                         channel was actually active this session.
%                         *** REQUIRED for correct channel selection ***
%   'redLEDPattern'/'blueLEDPattern'/'redLaserPattern'/'blueLaserPattern'
%                       - {power, pulseDuration} cell. Not used for channel
%                         selection (extractPlexonEvents reads real pulse
%                         timing off the data itself), but the configured
%                         pulseDuration is forwarded to extractPlexonEvents
%                         so it can warn if the measured median pulse
%                         duration doesn't match, and both values are used
%                         to annotate the summary plot.
%   'plotBehavior'      - true/false, plot a summary raster of behavior +
%                         opto events (default true)
%   'plotChannels'      - true/false, forwarded to extractPlexonEventsCore
%                         for raw-trace diagnostic plots (default false)
%   'save'              - true/false, forwarded to extractPlexonEvents,
%                         saves eventTable into data_*.mat (default true)

arguments
    sessionpath string
    options.task string
    options.redLED logical = false
    options.blueLED logical = false
    options.redLaser logical = false
    options.blueLaser logical = false
    options.redLEDPattern cell = {}
    options.blueLEDPattern cell = {}
    options.redLaserPattern cell = {}
    options.blueLaserPattern cell = {}
    options.plotBehavior logical = true
    options.plotChannels logical = false
    options.save logical = true
end

% sessionpath is typed `string` above, but everything downstream (disp/[]
% concatenation with session.name, save()'s filename arg) assumes plain
% char text -- mixing char literals with a string via [] silently builds a
% multi-element string array instead of concatenating, which breaks both
% the log lines and the final save() call. Force char here so fileparts
% and everything after it stays char.
sessionpath = char(sessionpath);

%% Resolve session.path to a folder (same logic as loadSessions.m)
if isfolder(sessionpath)
    session.path = sessionpath;
    [~, sessionName] = fileparts(sessionpath);
else
    [session.path, sessionName, ~] = fileparts(sessionpath);
end
session.name = sessionName;

%% Build thisSessionParams for extractPlexonEvents
paradigmOptions = {'lever','licking'}; % must match taskOptions in loadSessionData.m
paradigmIdx = find(strcmp(paradigmOptions, options.task));
if isempty(paradigmIdx)
    error('analyzeSessions: unrecognized task "%s" -- expected one of: %s', ...
        options.task, strjoin(paradigmOptions, ', '));
end

thisSessionParams.paradigm  = paradigmIdx;
thisSessionParams.redLED    = options.redLED;
thisSessionParams.blueLED   = options.blueLED;
thisSessionParams.redLaser  = options.redLaser;
thisSessionParams.blueLaser = options.blueLaser;

% {power, pulseDuration} per opto channel -- built once here and reused
% below both to tell extractPlexonEvents what pulse duration was actually
% configured (so it can flag a mismatch against what it measured) and to
% annotate the summary plot.
% NOTE: deliberately NOT struct('redLED', options.redLEDPattern, ...) --
% since each pattern is itself a cell array, struct() with cell-array
% values builds a struct ARRAY (one element per cell entry) instead of a
% scalar struct whose fields hold those cells, and optoPatterns.(sig)
% would then silently return just pattern{1} instead of the {power,
% duration} pair, breaking pattern{2} below. Plain field assignment avoids
% that struct() quirk entirely.
optoPatterns.redLED    = options.redLEDPattern;
optoPatterns.blueLED   = options.blueLEDPattern;
optoPatterns.redLaser  = options.redLaserPattern;
optoPatterns.blueLaser = options.blueLaserPattern;
optoNames = fieldnames(optoPatterns);
for i = 1:length(optoNames)
    sig = optoNames{i};
    pattern = optoPatterns.(sig);
    if numel(pattern) >= 2
        thisSessionParams.([sig 'PulseDuration_ms']) = pattern{2};
    else
        thisSessionParams.([sig 'PulseDuration_ms']) = [];
    end
end

%% Extract events (paradigm/opto channel selection, Schmitt thresholding, timestamps)
eventTable = extractPlexonEvents(session, thisSessionParams, ...
    plotChannels=options.plotChannels, ...
    save=options.save);

if isempty(eventTable)
    warning('analyzeSessions: no events extracted for session %s -- nothing to summarize.', session.name);
    return
end

%% Basic per-channel summary (always printed, cheap sanity check)
channelsPresent = unique(eventTable.channel);
disp(['Summary for ', session.name, ':']);
for i = 1:length(channelsPresent)
    ch = channelsPresent{i};
    n = sum(strcmp(eventTable.channel, ch));
    medianDur_ms = median(eventTable.duration_s(strcmp(eventTable.channel, ch))) * 1000;
    fprintf('   %-12s n=%-6d median duration=%.1f ms\n', ch, n, medianDur_ms);
end

%% Optional summary plot: raster of behavior + opto events over session time
if options.plotBehavior
    figure('Name', [session.name, '_behaviorSummary']);
    hold on;

    colors = lines(length(channelsPresent));
    for i = 1:length(channelsPresent)
        ch = channelsPresent{i};
        onsets = eventTable.onsetTime_s(strcmp(eventTable.channel, ch));
        scatter(onsets, i*ones(size(onsets)), 10, colors(i,:), 'filled');
    end

    yticks(1:length(channelsPresent));
    yticklabels(channelsPresent);
    xlabel('Time (s)');
    title([session.name, ' -- event raster (', options.task, ')']);

    % Annotate opto patterns on the plot if provided (label only, not
    % used for channel selection -- extractPlexonEvents reads real
    % pulse timing off the data itself). optoPatterns/optoNames were
    % already built above, alongside thisSessionParams.
    annotationLines = {};
    for i = 1:length(optoNames)
        sig = optoNames{i};
        pattern = optoPatterns.(sig);
        if ismember(sig, channelsPresent) && ~isempty(pattern)
            annotationLines{end+1} = sprintf('%s: %sV, %sms', sig, num2str(pattern{1}), num2str(pattern{2})); %#ok<AGROW>
        end
    end
    if ~isempty(annotationLines)
        text(0.02, 0.98, strjoin(annotationLines, newline), ...
            'Units', 'normalized', 'VerticalAlignment', 'top', 'FontSize', 8);
    end

    saveas(gcf, fullfile(session.path, ['Summary_behavior_', session.name, '.png']));
    disp(['Finished: saved behavior summary plot for ', session.name]);
end

end