function timeseriesTable = buildSessionTimeseries(eventTable, tStart_s, tEnd_s)
% buildSessionTimeseries  Turn a sparse per-channel eventTable (one row per
% on/off event) into a complete, gap-filled timeline covering
% [tStart_s, tEnd_s], partitioned into piecewise-constant segments -- one
% row per stretch of time during which every channel's state stayed the
% same. This makes "dead time" (no channel active) an explicit,
% timestamped segment instead of just an absence of rows.
%
% Kept ALIGNED with eventTable rather than a separate, disconnected table:
% eventTable must already have an `eventID` column (a stable row index,
% assigned by extractPlexonEvents.m after any relabeling/trimming). Each
% channel gets two columns per segment:
%   <channel>_active  - logical, true if that channel had an event running
%                        during this segment
%   <channel>_eventID - eventTable.eventID of the event active during this
%                        segment (NaN if inactive). Use it to pull the
%                        full event row straight out of eventTable, e.g.
%                        eventTable(timeseriesTable.lever_eventID(k), :)
% This is what makes the two tables navigable together: given a segment,
% you can always get back to the exact event (and its level/voltage/etc.)
% that produced it, and given an event, you can find every segment it
% covers by matching on eventID.
%
% INPUTS
%   eventTable - needs 'channel','onsetTime_s','offsetTime_s','eventID'.
%                Can be empty -- the whole window is then one dead-time
%                segment with no channel columns.
%   tStart_s, tEnd_s - window to cover, in seconds. Pass the trimmed
%                bounds for "wonky" (stim count > lever-press count)
%                sessions so this lines up with the trimmed eventTable, or
%                the full recording bounds otherwise (see
%                extractPlexonEvents.m / extractPlexonEventsCore.m's
%                sessionBounds output).
%
% OUTPUT
%   timeseriesTable - one row per segment, sorted by segmentStart_s:
%     segmentStart_s, segmentEnd_s, duration_s (all seconds)
%     <channel>_active, <channel>_eventID -- one pair per channel present
%       in eventTable
%     allChannelsOff (logical) -- true = dead time, no channel active

arguments
    eventTable
    tStart_s double
    tEnd_s double
end

if isempty(eventTable) || ~ismember('channel', eventTable.Properties.VariableNames)
    channels = {};
else
    channels = unique(eventTable.channel);
end

% Every event onset/offset (clipped to the window) is a point where some
% channel's state could change; sorting+deduping them gives the coarsest
% segmentation that still resolves every state change, without having to
% pick an arbitrary fixed sampling rate.
breakpoints = [tStart_s, tEnd_s];
if ~isempty(channels)
    onsets  = min(max(eventTable.onsetTime_s, tStart_s), tEnd_s);
    offsets = min(max(eventTable.offsetTime_s, tStart_s), tEnd_s);
    breakpoints = [breakpoints, onsets', offsets'];
end
breakpoints = unique(breakpoints);
nSeg = max(length(breakpoints) - 1, 0);

segmentStart_s = breakpoints(1:nSeg)';
segmentEnd_s   = breakpoints(2:nSeg+1)';
duration_s     = segmentEnd_s - segmentStart_s;
segMid         = (segmentStart_s + segmentEnd_s) / 2;

timeseriesTable = table(segmentStart_s, segmentEnd_s, duration_s);

activeAny = false(nSeg, 1);
for c = 1:length(channels)
    chRows    = strcmp(eventTable.channel, channels{c});
    chOnsets  = eventTable.onsetTime_s(chRows);
    chOffsets = eventTable.offsetTime_s(chRows);
    chEventID = eventTable.eventID(chRows);

    active  = false(nSeg, 1);
    eventID = nan(nSeg, 1);
    for k = 1:nSeg
        idx = find(chOnsets <= segMid(k) & chOffsets >= segMid(k), 1);
        if ~isempty(idx)
            active(k)  = true;
            eventID(k) = chEventID(idx);
        end
    end
    activeAny = activeAny | active;

    timeseriesTable.([channels{c} '_active'])  = active;
    timeseriesTable.([channels{c} '_eventID']) = eventID;
end

timeseriesTable.allChannelsOff = ~activeAny;

end
