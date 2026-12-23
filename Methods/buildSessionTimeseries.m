function timeseriesTable = buildSessionTimeseries(eventTable, window)
% buildSessionTimeseries  Turn the sparse eventTable (one row per on/off
% event) into a gap-filled timeline of the whole session: one row per stretch
% of time during which every channel's state stayed the same. Dead time
% becomes an explicit, timestamped segment instead of just an absence of rows.
%
% The two tables stay navigable together through eventTable.eventID: each
% channel contributes a <channel>_active column and a <channel>_eventID
% column, so from any segment you can pull the exact event row that produced
% it, and from any event you can find every segment it covers.
%
% INPUTS
%   eventTable - needs channel, onsetTime_s, offsetTime_s, eventID
%   window     - [start, end] of the session in seconds (the trimmed window,
%                so this lines up with the trimmed eventTable)
%
% OUTPUT
%   timeseriesTable - segmentStart_s/min, segmentEnd_s/min, duration_s, then
%                     <channel>_active and <channel>_eventID per channel, and
%                     allChannelsOff (true = dead time)

arguments
    eventTable table
    window (1,2) double
end

if isempty(eventTable)
    channels = strings(0,1);
else
    channels = unique(eventTable.channel);
end

% Every onset and offset is a point where some channel's state can change, so
% sorting them gives the coarsest segmentation that still resolves every
% change -- no arbitrary sampling rate needed.
breakpoints = window;
if ~isempty(channels)
    clipped = min(max([eventTable.onsetTime_s; eventTable.offsetTime_s], window(1)), window(2));
    breakpoints = [breakpoints, clipped'];
end
breakpoints = unique(breakpoints);

segmentStart_s = breakpoints(1:end-1)';
segmentEnd_s   = breakpoints(2:end)';
segmentMid_s   = (segmentStart_s + segmentEnd_s) / 2;

timeseriesTable = table(segmentStart_s, segmentEnd_s, segmentEnd_s - segmentStart_s, ...
    segmentStart_s/60, segmentEnd_s/60, ...
    'VariableNames', {'segmentStart_s','segmentEnd_s','duration_s','segmentStart_min','segmentEnd_min'});

anyActive = false(numel(segmentStart_s), 1);
for c = 1:numel(channels)
    rows = eventTable.channel == channels(c);

    % Events on a channel never overlap, so the last one to have started at a
    % given moment is the only one that can still be running: find it, then
    % check whether it has ended yet.
    channelOnset  = eventTable.onsetTime_s(rows);
    channelOffset = eventTable.offsetTime_s(rows);
    latest = discretize(segmentMid_s, [channelOnset; Inf]);

    active = ~isnan(latest);
    active(active) = channelOffset(latest(active)) >= segmentMid_s(active);

    eventID = nan(size(active));
    ids = eventTable.eventID(rows);
    eventID(active) = ids(latest(active));

    anyActive = anyActive | active;
    timeseriesTable.(channels(c) + "_active")  = active;
    timeseriesTable.(channels(c) + "_eventID") = eventID;
end

timeseriesTable.allChannelsOff = ~anyActive;

end
