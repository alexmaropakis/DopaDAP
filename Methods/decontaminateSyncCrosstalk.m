function [eventTable, nRemoved] = decontaminateSyncCrosstalk(eventTable, optoSignals, syncSignals, pulseDuration_ms, options)
% decontaminateSyncCrosstalk  Drop stim-channel events that are really a sync
% pulse bleeding across, not light.
%
% A sync line bleeds into neighbouring stim channels hard enough to cross
% their threshold (seen on blueLED/AI06, which sits between the two rigs' sync
% lines on AI05 and AI08), where it would otherwise be counted as a genuine
% pulse. Crosstalk gives itself away twice over: it happens while a sync line
% is actually high, and it is as short as a sync pulse rather than as long as
% the stim this session delivered. Both have to hold before an event is
% removed. Every sync line in the recording is checked, including the other
% rig's -- it is often left running through a whole session.
%
% SAFETY: if this session's own stim pulses are about as long as a sync pulse,
% the two cannot be told apart, so that sync line is skipped with a warning --
% leaving a little crosstalk in is far better than silently deleting real stim.
%
% INPUTS
%   eventTable       - labeled event table from extractEvents.m
%   optoSignals      - stim channel names active this session
%   syncSignals      - every sync channel name in the recording
%   pulseDuration_ms - stim pulse duration this session delivered (from the
%                      filename); [] skips the "is it really stim?" check
%   options.tolFrac  - duration match tolerance, as a fraction of the
%                      reference duration

arguments
    eventTable table
    optoSignals cell
    syncSignals cell
    pulseDuration_ms double = []
    options.tolFrac double = 0.3
end

nRemoved = 0;
if isempty(eventTable) || isempty(optoSignals)
    return
end

duration_ms = eventTable.duration_s * 1000;
isCrosstalk = false(height(eventTable), 1);

for s = 1:numel(syncSignals)
    syncRows = eventTable.channel == syncSignals{s};
    if ~any(syncRows)
        continue
    end

    syncDuration_ms = median(duration_ms(syncRows));
    if ~isempty(pulseDuration_ms) && ...
            abs(pulseDuration_ms - syncDuration_ms) <= options.tolFrac * syncDuration_ms
        warning(['decontaminateSyncCrosstalk: this session''s stim pulses (%g ms) are as long as a ', ...
            '%s pulse (%.0f ms), so the two cannot be told apart -- skipping that line.'], ...
            pulseDuration_ms, syncSignals{s}, syncDuration_ms);
        continue
    end

    syncOnset  = eventTable.onsetTime_s(syncRows);
    syncOffset = eventTable.offsetTime_s(syncRows);

    for o = 1:numel(optoSignals)
        optoRows = find(eventTable.channel == optoSignals{o});
        if isempty(optoRows)
            continue
        end

        looksLikeSync = abs(duration_ms(optoRows) - syncDuration_ms) <= options.tolFrac * syncDuration_ms;
        if ~isempty(pulseDuration_ms)
            looksLikeSync = looksLikeSync & ...
                abs(duration_ms(optoRows) - pulseDuration_ms) > options.tolFrac * pulseDuration_ms;
        end

        duringSync = arrayfun(@(on, off) any(syncOnset <= off & syncOffset >= on), ...
            eventTable.onsetTime_s(optoRows), eventTable.offsetTime_s(optoRows));

        isCrosstalk(optoRows(looksLikeSync & duringSync)) = true;
    end
end

nRemoved = sum(isCrosstalk);
if nRemoved > 0
    warning('decontaminateSyncCrosstalk: removed %d stim event(s) that were sync crosstalk.', nRemoved);
    eventTable = eventTable(~isCrosstalk, :);
end

end
