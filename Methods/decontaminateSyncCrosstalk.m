function [eventTable, nRemoved, refDuration_ms] = decontaminateSyncCrosstalk(eventTable, optoChannels, syncChannels, options)
% decontaminateSyncCrosstalk  Strip opto-channel events that are actually
% sync-pulse crosstalk, not real stim.
%
% The sync line (AI08) is known to bleed into a nearby opto channel
% (observed on blueLED/AI06) and cross the Schmitt threshold there too,
% getting misdetected as a genuine stim pulse. These crosstalk artifacts
% are short and match the sync channel's own pulse width, unlike real opto
% pulses -- so any opto-channel event whose duration lands close to the
% sync pulse duration gets dropped entirely (flattened back to baseline,
% as if it never fired), rather than being counted as real stim.
%
% INPUTS
%   eventTable   - full session eventTable (needs 'channel','duration_s')
%   optoChannels - cell array of channel names to check, e.g. the
%                  extractPlexonEvents.m optoFlags list
%   syncChannels - cell array of sync channel names, e.g. {'syncPulse'}
%                  (default {} -- nothing to measure, falls back to
%                  options.syncPulseDuration_ms)
%   options.syncPulseDuration_ms double = 50 -- fallback reference
%                  duration if this session has no detected sync events to
%                  measure directly (empirically, sync crosstalk is ~50ms)
%   options.tolFrac double = 0.3 -- match tolerance, as a fraction of the
%                  reference sync duration
%
% OUTPUTS
%   eventTable     - same table with contaminated rows removed
%   nRemoved       - how many rows got dropped (for logging)
%   refDuration_ms - the reference duration actually used (measured from
%                  this session's own sync events when available, else
%                  the fallback) -- also for logging

arguments
    eventTable
    optoChannels cell
    syncChannels cell = {}
    options.syncPulseDuration_ms double = 50
    options.tolFrac double = 0.3
end

nRemoved = 0;
refDuration_ms = options.syncPulseDuration_ms;

if isempty(eventTable)
    return
end

% Prefer this session's OWN measured sync pulse duration over the
% hardcoded fallback -- more robust to any hardware/timing drift.
syncRows = ismember(eventTable.channel, syncChannels);
if any(syncRows)
    refDuration_ms = median(eventTable.duration_s(syncRows)) * 1000;
end

optoRows = ismember(eventTable.channel, optoChannels);
measuredDuration_ms = eventTable.duration_s * 1000;
isContamination = optoRows & abs(measuredDuration_ms - refDuration_ms) <= options.tolFrac * refDuration_ms;

nRemoved = sum(isContamination);
eventTable = eventTable(~isContamination, :);

end
