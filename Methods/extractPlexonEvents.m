function [eventTable, timeseriesTable] = extractPlexonEvents(session,thisSessionParams,options)
arguments
    session struct
    thisSessionParams struct
    options.channelMap struct = defaultChannelMap()
    options.threshFrac double = [0.3,0.7]
    options.manualThresholds struct = struct()
    options.minEventSamples double = 2
    options.maxClusters double = 4
    options.plotChannels logical = false
    options.save logical = true
    options.pulseDurationTolFrac double = 0.2 % flag a mismatch beyond this fraction of the configured duration
end

% Locate the .mat file inside this session's folder
matFiles = dir(fullfile(session.path, '*.mat'));
if isempty(matFiles)
    error('No .mat file found in session folder: %s', session.path);
elseif numel(matFiles) > 1
    warning('Multiple .mat files found in %s, using the first: %s', session.path, matFiles(1).name);
end
matFile = fullfile(matFiles(1).folder, matFiles(1).name);

% Paradigm determines ALL possible behavior channels for that paradigm
paradigmOptions = {'lever', 'licking'}; % 1 = lever, 2 = licking
paradigmName = paradigmOptions{thisSessionParams.paradigm};
signalToChannel = struct(); % signal name -> AI channel name
if isfield(options.channelMap.paradigm, paradigmName)
    paradigmMap = options.channelMap.paradigm.(paradigmName);
    behaviorSignals = fieldnames(paradigmMap);
    for i = 1:length(behaviorSignals)
        sig = behaviorSignals{i};
        signalToChannel.(sig) = paradigmMap.(sig);
    end
else
    warning('No channels mapped for paradigm %s -- skipping!!!', paradigmName);
end

% Opto flags each independently gate their own stim channel
optoFlags = {'redLED','blueLED','redLaser','blueLaser'};
for i = 1:length(optoFlags)
    sig = optoFlags{i};
    if thisSessionParams.(sig) % true = this opto channel is active this session
        if isfield(options.channelMap.opto, sig)
            signalToChannel.(sig) = options.channelMap.opto.(sig);
        else
            warning('No channel mapped for opto signal %s -- skipping!!!', sig);
        end
    end
end

% Sync pulse(s): always extracted, not gated by any per-session flag the
% way opto channels are -- it's a hardware alignment reference expected on
% every session.
if isfield(options.channelMap, 'sync')
    syncSignals = fieldnames(options.channelMap.sync);
    for i = 1:length(syncSignals)
        sig = syncSignals{i};
        signalToChannel.(sig) = options.channelMap.sync.(sig);
    end
else
    syncSignals = {};
end

signalsToExtract = fieldnames(signalToChannel);
channelList = struct2cell(signalToChannel)';
channelNames = signalsToExtract';

if length(unique(channelList)) < length(channelList)
    error(['Two or more signals in channelMap point to the same AI channel ', ...
           '(%s) -- fix defaultChannelMap() before continuing, or the ', ...
           'relabeling step below will misattribute events.'], strjoin(channelList, ', '));
end

disp(['************ Extracting events for ', session.name, ': ', strjoin(signalsToExtract, ', '), ' ************']);

% Run extraction, thresholding, timestamping
[rawTable, sessionBounds] = extractPlexonEventsCore(matFile, channelList, ...
    threshFrac=options.threshFrac, ...
    manualThresholds=options.manualThresholds, ...
    minEventSamples=options.minEventSamples, ...
    maxClusters=options.maxClusters, ...
    plotChannels=options.plotChannels);

% Re-label AI channel names with their semantic names
eventTable = rawTable;
% Default timeseries window is the full raw recording (sessionBounds);
% overridden below if the session gets trimmed for looking "wonky" (stim
% count > lever-press count).
timelineStart_s = sessionBounds(1);
timelineEnd_s   = sessionBounds(2);

if ~isempty(eventTable)
    for i = 1:length(channelList)
        eventTable.channel(strcmp(eventTable.channel, channelList{i})) = channelNames(i);
    end
    eventTable = sortrows(eventTable, 'onsetTime_s');

    % The sync line (AI08) is known to bleed into a nearby opto channel
    % (observed on blueLED/AI06) and cross the Schmitt threshold there
    % too, getting misdetected as a real stim pulse -- these crosstalk
    % artifacts are short and match the sync channel's own pulse width, so
    % strip them out before counting anything below. See
    % decontaminateSyncCrosstalk.m.
    [eventTable, nDecontaminated, syncRefDuration_ms] = decontaminateSyncCrosstalk(eventTable, optoFlags, syncSignals);
    if nDecontaminated > 0
        warning('%s: removed %d opto-channel event(s) matching sync-pulse crosstalk (~%.1fms duration), not real stim.', ...
            session.name, nDecontaminated, syncRefDuration_ms);
    end

    % If stim STILL fired more times than the animal pressed the lever
    % after decontamination, the opto channel likely kept going after the
    % behavioral session actually ended (leftover/looping stim, noise,
    % etc.) -- trim the session down to 5s past the last real lever press
    % so those trailing events don't get analyzed as if they happened
    % during the task. The session START is left untouched -- only
    % trailing events get cut. Only applies in this scenario -- sessions
    % where stim count is in line with lever presses are left as-is.
    leverRows = strcmp(eventTable.channel, 'lever');
    stimRows  = ismember(eventTable.channel, optoFlags);
    nLeverPresses = sum(leverRows);
    nStim = sum(stimRows);
    if nLeverPresses > 0 && nStim > nLeverPresses
        timelineEnd_s = max(eventTable.offsetTime_s(leverRows)) + 5;
        inWindow = eventTable.onsetTime_s <= timelineEnd_s;
        % Sync pulses are a hardware alignment reference for the WHOLE
        % recording, not a behavioral/stim event -- never drop them here
        % even though everything else gets trimmed to the behavioral
        % window. (timeseriesTable below is still windowed, so a sync
        % pulse outside it just won't show up as "active" there.)
        isSync = ismember(eventTable.channel, syncSignals);
        keep = inWindow | isSync;
        nDropped = sum(~keep);
        eventTable = eventTable(keep, :);
        warning(['%s: stim count (%d) exceeded lever-press count (%d) -- trimmed session to ', ...
            '%.2fs past the last lever press, dropping %d trailing event(s).'], ...
            session.name, nStim, nLeverPresses, timelineEnd_s, nDropped);
    end

    % Stable per-row ID, assigned after any trimming, so eventTable and
    % timeseriesTable can reference the exact same events by index (see
    % buildSessionTimeseries.m) instead of by fragile row position.
    eventTable.eventID = (1:height(eventTable))';

    % Per-channel ordinal index (1st, 2nd, ... event of THAT channel, in
    % temporal order) -- e.g. the Nth sync pulse or Nth lever press.
    % eventTable is already time-sorted, so this is just a running count
    % per channel.
    eventTable.channelEventIndex = zeros(height(eventTable), 1);
    uniqueChannels = unique(eventTable.channel);
    for i = 1:length(uniqueChannels)
        chRows = strcmp(eventTable.channel, uniqueChannels{i});
        eventTable.channelEventIndex(chRows) = (1:sum(chRows))';
    end

    % Flag any active opto channel whose measured pulse duration doesn't
    % match what the session was configured to deliver -- catches wiring
    % mistakes, wrong dialog entries, or hardware not doing what was asked.
    for i = 1:length(optoFlags)
        sig = optoFlags{i};
        durationField = [sig 'PulseDuration_ms'];
        if ~thisSessionParams.(sig) || ~isfield(thisSessionParams, durationField) ...
                || isempty(thisSessionParams.(durationField))
            continue
        end
        sigRows = strcmp(eventTable.channel, sig);
        if ~any(sigRows)
            continue
        end
        expectedDuration_ms = thisSessionParams.(durationField);
        measuredDuration_ms = median(eventTable.duration_s(sigRows)) * 1000;
        if abs(measuredDuration_ms - expectedDuration_ms) > options.pulseDurationTolFrac * expectedDuration_ms
            warning('%s: %s median pulse duration (%.1fms) does not match the configured pulse duration (%.1fms).', ...
                session.name, sig, measuredDuration_ms, expectedDuration_ms);
        end
    end
end

% Gap-filled timeline covering the same window as eventTable (trimmed or
% not), cross-referenced to it by eventID -- see buildSessionTimeseries.m.
% From these two tables together: inter-event intervals are
% diff(eventTable.onsetTime_s(strcmp(eventTable.channel,'lever'))); a
% raster/cumulative-press curve is a plot of those same onset times (with
% cumsum for the latter); and looking up what was happening at any point
% in the session is timeseriesTable(timeseriesTable.segmentStart_s<=t &
% timeseriesTable.segmentEnd_s>=t, :).
timeseriesTable = buildSessionTimeseries(eventTable, timelineStart_s, timelineEnd_s);

% Save data
if options.save
    dataOutputName = fullfile(session.path, ['data_', session.name, '.mat']);
    % '-append' only works on a file that already exists -- it does not
    % create one, so a session's first save (e.g. right after
    % organizeRecordingFiles.m drops it into a fresh, empty folder) needs
    % a plain save() instead or it errors with "Unable to write file".
    if isfile(dataOutputName)
        save(dataOutputName, 'eventTable', 'timeseriesTable', '-append');
    else
        save(dataOutputName, 'eventTable', 'timeseriesTable');
    end
    disp(['Finished! Saved eventTable + timeseriesTable to ', dataOutputName]);
end

end

function map = defaultChannelMap()
% Edit to match actual Plexon rig wiring

% Behavior channels
map.paradigm.lever.lever      = 'AI07';
map.paradigm.licking.lickLeft  = 'AI03';
map.paradigm.licking.lickRight = 'AI04';

% Stim channels
map.opto.redLED    = 'AI02';
map.opto.blueLED   = 'AI06';
map.opto.blueLaser = 'AI01';
% redLaser isn't wired up yet -- AI08 is the sync pulse channel instead
% (see map.sync below). Give redLaser a real AI channel here once it is.

% Alignment channel(s): always extracted below regardless of paradigm/opto
% flags -- it's a hardware timing reference, not a per-session behavior.
map.sync.syncPulse = 'AI08';

end