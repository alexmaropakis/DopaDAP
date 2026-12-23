function session = loadSession(sessionPath, selection, options)
% loadSession  Process one recording end to end and save the result.
%
% Reads the session's parameters off its filename, pulls only the AI channels
% the selected paradigm and stim need out of the Plexon file, thresholds them
% into events, strips sync crosstalk, trims any overlap with a neighbouring
% session, and writes <session>_processed.mat.
%
% Results go to <session>_processed.mat as four variables, following
% NeuroDAP's convention of keeping what a session IS separate from how it was
% run: `session` (identity), `params` (paradigm, stim, channels, window),
% `eventTable` and `timeseriesTable`. A session that already has that file is
% read straight back out of it unless reprocessing is asked for.
%
% INPUTS
%   sessionPath - session folder, or the recording .mat inside it
%   selection   - .paradigm ('lever'|'licking'), .reprocess (logical), and one
%                 logical per stim type in sessionChannelMap, as returned by
%                 inputSessionParams.m. No stim selected = a baseline session:
%                 behavior and sync channels only.
%
%                 .reprocess false REUSES <session>_processed.mat where it
%                 exists -- including the paradigm and stim it was saved with,
%                 so a changed selection has no effect until it is ticked.
%                 Leaving the field out processes from the recording.
%
% OPTIONS
%   save         - write <session>_processed.mat
%   plotChannels - raw-trace diagnostic plots (forwarded to extractEvents)
%
% OUTPUT
%   session - .name .path .animal .date .paradigm, plus .params, .eventTable
%             and .timeseriesTable for use downstream

arguments
    sessionPath (1,:) char
    selection struct
    options.save logical = true
    options.plotChannels logical = false
end

%% Locate the session folder and its recording
if isfolder(sessionPath)
    sessionDir = sessionPath;
else
    sessionDir = fileparts(sessionPath);
end
[~, sessionName] = fileparts(sessionDir);
processedFile = fullfile(sessionDir, [sessionName, '_processed.mat']);

reprocess = ~isfield(selection, 'reprocess') || selection.reprocess;
if ~reprocess && isfile(processedFile)
    session = packageSession(load(processedFile));
    fprintf(['*** %s: reusing saved data (%s, %s) -- tick reprocess to ', ...
        're-extract from the recording ***\n'], sessionName, session.paradigm, ...
        session.params.stimDescription);
    return
end

% What this pipeline wrote is not the raw recording.
recordings = dir(fullfile(sessionDir, '*.mat'));
recordings = recordings(~endsWith({recordings.name}, '_processed.mat'));
if isempty(recordings)
    error('loadSession: no recording .mat found in %s -- run organizeRecordingFiles.m first.', sessionDir);
elseif numel(recordings) > 1
    warning('loadSession: %d recordings in %s, using %s.', numel(recordings), sessionDir, recordings(1).name);
end
matFile = fullfile(recordings(1).folder, recordings(1).name);

%% Session parameters: paradigm and stim as selected, the rest from the filename
info = parseSessionName(sessionName);
map  = sessionChannelMap();

paradigm = selection.paradigm;
if ~isfield(map.behavior, paradigm)
    error('loadSession: unknown paradigm "%s".', paradigm);
end
if ~isempty(info.paradigm) && ~strcmp(info.paradigm, paradigm)
    warning('loadSession: "%s" is named a %s session but was run as %s.', ...
        sessionName, info.paradigm, paradigm);
end

stimTypes  = fieldnames(map.opto);
stimFlags  = cellfun(@(type) logical(selection.(type)), stimTypes);
stim       = cell2struct(num2cell(stimFlags), stimTypes, 1);
activeStim = stimTypes(stimFlags)';

stimDescription = describeStim(activeStim, info);
fprintf('*************** %s ***************\n', sessionName);
fprintf('   %s | %s | %s | %s\n', info.animal, info.dateStr, paradigm, stimDescription);

%% Channels to extract
% This paradigm's behavior lines and its rig's sync pulse, the stim lines
% selected for this session, plus every other paradigm's behavior and sync
% lines -- signal on those means two sessions overlap in one recording (see
% trimSession.m).
channels           = map.behavior.(paradigm);
behaviorSignals    = fieldnames(channels)';
channels.syncPulse = map.sync.(paradigm);

for i = 1:numel(activeStim)
    channels.(activeStim{i}) = map.opto.(activeStim{i});
end

otherBehaviorSignals = {};
otherSyncSignals     = {};
for p = string(fieldnames(map.behavior))'
    if p == paradigm
        continue
    end
    otherBehavior = fieldnames(map.behavior.(p))';
    for i = 1:numel(otherBehavior)
        channels.(otherBehavior{i}) = map.behavior.(p).(otherBehavior{i});
    end
    syncName = char(p + "Sync");
    channels.(syncName) = map.sync.(p);
    otherBehaviorSignals = [otherBehaviorSignals, otherBehavior]; %#ok<AGROW>
    otherSyncSignals     = [otherSyncSignals, {syncName}];        %#ok<AGROW>
end

%% Extract, clean, trim
[eventTable, bounds] = extractEvents(matFile, channels, plotChannels=options.plotChannels);

eventTable = decontaminateSyncCrosstalk(eventTable, activeStim, ...
    [{'syncPulse'}, otherSyncSignals], info.pulseDuration_ms);
[eventTable, window] = trimSession(eventTable, behaviorSignals, ...
    otherBehaviorSignals, otherSyncSignals, bounds);

% Stable row ID (assigned after trimming, so it matches what is saved) plus a
% per-channel ordinal, e.g. the 12th lever press of the session.
eventTable.eventID = (1:height(eventTable))';
eventTable.channelEventIndex = zeros(height(eventTable), 1);
for channel = unique(eventTable.channel)'
    rows = eventTable.channel == channel;
    eventTable.channelEventIndex(rows) = (1:sum(rows))';
end

timeseriesTable = buildSessionTimeseries(eventTable, window);

%% Summarize, and check the stim matches what the filename promised
fprintf('   kept %.1f-%.1f min:\n', window(1)/60, window(2)/60);
for channel = unique(eventTable.channel)'
    rows = eventTable.channel == channel;
    fprintf('      %-12s n = %-6d median duration = %7.1f ms\n', ...
        channel, sum(rows), median(eventTable.duration_s(rows)) * 1000);
end

for i = 1:numel(activeStim)
    rows = eventTable.channel == activeStim{i};
    if ~any(rows)
        warning('loadSession: %s was selected but its channel recorded nothing -- wrong stim type?', ...
            activeStim{i});
        continue
    end
    measured_ms = median(eventTable.duration_s(rows)) * 1000;
    if ~isempty(info.pulseDuration_ms) && abs(measured_ms - info.pulseDuration_ms) > 0.02 * info.pulseDuration_ms
        warning('loadSession: %s pulses measure %.1f ms but the filename says %g ms.', ...
            activeStim{i}, measured_ms, info.pulseDuration_ms);
    end
end

%% Package and save
session = struct('name', sessionName, 'path', sessionDir, ...
    'animal', info.animal, 'date', info.date, 'paradigm', paradigm);

params = struct('stim', stim, 'activeStim', {activeStim}, ...
    'stimDescription', stimDescription, 'power_mW', info.power_mW, ...
    'pulseDuration_ms', info.pulseDuration_ms, 'delay_ms', info.delay_ms, ...
    'channels', channels, 'behaviorSignals', {behaviorSignals}, 'window_s', window);

if options.save
    save(processedFile, 'session', 'params', 'eventTable', 'timeseriesTable');
    fprintf('   saved %s\n', processedFile);
end

session = packageSession(struct('session', session, 'params', params, ...
    'eventTable', eventTable, 'timeseriesTable', timeseriesTable));

end

function session = packageSession(processed)
% The saved file keeps session, params, eventTable and timeseriesTable apart;
% downstream code works with one struct per session, so put them together the
% same way whether they were just computed or read back from disk.
session = processed.session;
session.animal = lower(session.animal); % files saved before parseSessionName lowercased it
session.params = processed.params;
session.eventTable = processed.eventTable;
session.timeseriesTable = processed.timeseriesTable;
end

function text = describeStim(activeStim, info)
% One-line description of what this session delivered, for logs and titles.
if isempty(activeStim)
    text = 'no stim';
    return
end
text = strjoin([{strjoin(activeStim, '+')}, stimSettings(info)], ', ');
end
