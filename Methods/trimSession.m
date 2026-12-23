function [eventTable, window] = trimSession(eventTable, behaviorSignals, otherBehaviorSignals, otherSyncSignals, bounds, options)
% trimSession  Cut a recording down to the stretch that actually belongs to
% this paradigm.
%
% Rigs get left running: a lever recording can keep going into the start of
% the next licking session, so its tail holds that session's licking rather
% than anything this one is about. Behavior on another paradigm's channels is
% the only thing that triggers a trim -- the other rig's sync line is often
% simply left on for a whole recording with no session behind it, so on its
% own it means nothing. Once another session IS established, though, its sync
% pulse marks where it began more precisely than its first lick does, so the
% cut is moved back to there.
%
% The recording is split at that boundary and only the side holding most of
% this paradigm's own behavior is kept, which covers both the rig running past
% the end of this session and this session starting inside the previous one.
% Off-paradigm rows are dropped either way: they are another session's data.
%
% INPUTS
%   eventTable           - labeled event table from extractEvents.m
%   behaviorSignals      - this paradigm's behavior channel names
%   otherBehaviorSignals - the other paradigms' behavior channel names
%   otherSyncSignals     - the other paradigms' sync channel names
%   bounds               - [start, end] of the raw recording in seconds
%   options.minEvents    - events needed on a channel before it counts as
%                          real signal rather than stray noise
%
% OUTPUTS
%   eventTable - trimmed, with off-paradigm rows removed
%   window     - [start, end] in seconds of the kept stretch

arguments
    eventTable table
    behaviorSignals cell
    otherBehaviorSignals cell
    otherSyncSignals cell
    bounds (1,2) double
    options.minEvents double = 10
end

window = bounds;
offParadigm = [otherBehaviorSignals, otherSyncSignals];
if isempty(eventTable)
    return
end

overlapRows = signalRows(eventTable, otherBehaviorSignals, options.minEvents);
if any(overlapRows)
    overlap = [min(eventTable.onsetTime_s(overlapRows)), max(eventTable.offsetTime_s(overlapRows))];

    % Pull the boundary back to the other rig's sync pulse, but only if that
    % sync starts after this session's own behavior did -- otherwise it was
    % just left running and marks nothing.
    ownOnset  = eventTable.onsetTime_s(ismember(eventTable.channel, behaviorSignals));
    syncRows  = signalRows(eventTable, otherSyncSignals, options.minEvents);
    if any(syncRows) && ~isempty(ownOnset) && min(eventTable.onsetTime_s(syncRows)) > min(ownOnset)
        overlap = [min(overlap(1), min(eventTable.onsetTime_s(syncRows))), ...
                   max(overlap(2), max(eventTable.offsetTime_s(syncRows)))];
    end

    % Keep whichever side of the overlap holds more of this session's behavior.
    if sum(ownOnset < overlap(1)) >= sum(ownOnset > overlap(2))
        window = [bounds(1), overlap(1)];
    else
        window = [overlap(2), bounds(2)];
    end

    inWindow = eventTable.onsetTime_s >= window(1) & eventTable.onsetTime_s <= window(2);
    warning(['trimSession: this recording overlaps another session -- trimmed to %.1f-%.1f min ', ...
        '(%d of %d event(s) dropped).'], window(1)/60, window(2)/60, sum(~inWindow), height(eventTable));
    eventTable = eventTable(inWindow, :);
end

eventTable = eventTable(~ismember(eventTable.channel, offParadigm), :);

end

function rows = signalRows(eventTable, signals, minEvents)
% Rows belonging to channels with enough events to be real signal.
rows = false(height(eventTable), 1);
for i = 1:numel(signals)
    channelRows = eventTable.channel == signals{i};
    if sum(channelRows) >= minEvents
        rows = rows | channelRows;
        fprintf('   off-paradigm signal on %s: %d event(s)\n', signals{i}, sum(channelRows));
    end
end
end
