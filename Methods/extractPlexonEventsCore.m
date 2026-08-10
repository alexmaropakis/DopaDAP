function [eventTable, sessionBounds] = extractPlexonEventsCore(matFile, channelList, options)
% extractPlexonEventsCore  Convert Plexon AI voltage traces into discrete
% events using Schmitt (hysteresis) thresholding.
%
% sessionBounds = [tStart_s, tEnd_s] spans the full raw recording (across
% every channel actually loaded, whether or not it had detectable events)
% -- used by extractPlexonEvents.m to build a gap-filled timeseries table
% that covers the whole session, not just where events happened.

arguments
    matFile char
    channelList cell = {}
    options.threshFrac double = [0.3, 0.7]
    options.manualThresholds struct = struct()
    options.minEventSamples double = 2
    options.maxClusters double = 4
    options.minCountFrac double = 0.001
    options.plotChannels logical = false
end

%% Determine channels to process
matInfo = whos('-file', matFile);
allVarNames = {matInfo.name};
aiTraceNames = allVarNames(~cellfun('isempty', regexp(allVarNames, '^AI\d+$', 'once')));

if isempty(channelList)
    channelList = aiTraceNames;
    disp(['No channelList given -- auto-scanning all channels: ', strjoin(channelList, ', ')]);
end

rows = {};
sessionStart_s = Inf;
sessionEnd_s   = -Inf;

for c = 1:length(channelList)
    chName = channelList{c};
    if ~ismember(chName, aiTraceNames)
        warning('%s not found in %s, skipping.', chName, matFile);
        continue
    end

    disp(['Processing ', chName, ' ...']);
    S = load(matFile, chName, [chName '_ts'], [chName '_ts_step']);
    trace = S.(chName)(:)'; % row vector
    ts0   = S.([chName '_ts']);
    dt    = S.([chName '_ts_step']);
    Fs    = 1/dt;

    % Track the full span of the recording regardless of whether this
    % channel ends up contributing any events below.
    sessionStart_s = min(sessionStart_s, ts0);
    sessionEnd_s   = max(sessionEnd_s, ts0 + (length(trace) - 1) * dt);

    %% Detect voltage levels (baseline + one or more event levels)
    levels = detectVoltageLevels(trace, options.maxClusters, options.minCountFrac);
    baselineLevel = levels(1);
    eventLevels = levels(2:end);

    if isempty(eventLevels)
        disp(['   ', chName, ': no distinct event level detected -- skipped.']);
        continue
    end
    if length(eventLevels) > 1
        disp(['   ', chName, ': detected ', num2str(length(eventLevels)), ...
              ' distinct event levels -- verify these are real with plotChannels=true, ', ...
              'not artifacts.']);
    end

    %% Determine ONE segmentation threshold based on the LOWEST event level
    if isfield(options.manualThresholds, chName)
        manual = options.manualThresholds.(chName);
        threshLow = manual(1); threshHigh = manual(2);
    else
        lowestEventLevel = min(eventLevels);
        gap = lowestEventLevel - baselineLevel;
        threshLow  = baselineLevel + options.threshFrac(1) * gap;
        threshHigh = baselineLevel + options.threshFrac(2) * gap;
    end

    %% Vectorized Schmitt trigger -- segments ALL events regardless of height
    binarized = schmittTrigger(trace, threshLow, threshHigh);

    edges = diff([false, binarized, false]);
    onsets  = find(edges == 1);
    offsets = find(edges == -1) - 1;

    durSamples = offsets - onsets + 1;
    keep = durSamples >= options.minEventSamples;
    onsets = onsets(keep); offsets = offsets(keep); durSamples = durSamples(keep);

    if isempty(onsets)
        disp(['   ', chName, ': no events survived minEventSamples filter.']);
        continue
    end

    %% Classify each event's level by its peak voltage (nearest cluster)
    nEv = length(onsets);
    peakVoltage = zeros(1, nEv);
    levelIdx = zeros(1, nEv);
    for e = 1:nEv
        segment = trace(onsets(e):offsets(e));
        peakVoltage(e) = max(segment);
        [~, levelIdx(e)] = min(abs(peakVoltage(e) - eventLevels));
    end

    %% Vectorized timestamp conversion
    onsetTimes  = ts0 + (onsets  - 1) * dt;
    offsetTimes = ts0 + (offsets - 1) * dt;
    durations   = durSamples * dt;

    newRows = [ repmat({chName}, nEv, 1), num2cell(levelIdx(:)), num2cell(peakVoltage(:)), ...
                repmat({threshLow}, nEv, 1), repmat({threshHigh}, nEv, 1), ...
                num2cell(onsets(:)), num2cell(offsets(:)), ...
                num2cell(onsetTimes(:)), num2cell(offsetTimes(:)), ...
                num2cell(durations(:)), repmat({Fs}, nEv, 1) ];
    rows = [rows; newRows]; %#ok<AGROW>

    %% Optional diagnostic plot
    if options.plotChannels
        t = ts0 + (0:length(trace)-1)*dt;
        figure('Name', chName);
        plot(t, trace); hold on;
        yline(threshLow, 'b--', 'threshLow');
        yline(threshHigh, 'm--', 'threshHigh');
        for k = 1:nEv
            xline(onsetTimes(k), 'g');
            xline(offsetTimes(k), 'r');
        end
        title([chName, ' -- Schmitt-detected events (', num2str(length(eventLevels)), ' level(s))']);
        xlabel('Time (s)'); ylabel('Voltage');
    end
end

% All time fields are in seconds and all voltage fields are in volts --
% baked into the column names so the units are unambiguous wherever this
% table gets read (in MATLAB or otherwise), not just where it's computed.
eventTable = cell2table(rows, 'VariableNames', ...
    {'channel','level','peakVoltage_V','threshLow_V','threshHigh_V', ...
     'onsetSample','offsetSample','onsetTime_s','offsetTime_s','duration_s','Fs_Hz'});
if ~isempty(eventTable)
    eventTable = sortrows(eventTable, 'onsetTime_s');
end

% No channel was ever actually loaded (empty/unmatched channelList) --
% fall back to [0, 0] rather than leaving the Inf/-Inf sentinels in place.
if isinf(sessionStart_s) || isinf(sessionEnd_s)
    sessionBounds = [0, 0];
else
    sessionBounds = [sessionStart_s, sessionEnd_s];
end

end


function binarized = schmittTrigger(trace, threshLow, threshHigh)
% Vectorized hysteresis (Schmitt trigger) thresholding.
% State goes HIGH when trace crosses above threshHigh, and only returns
% LOW once trace drops below threshLow. Between the two thresholds, the
% previous state is held -- this is what gives hysteresis its noise
% immunity vs. a single fixed threshold.

    state = nan(1, length(trace));
    state(trace >= threshHigh) = 1;
    state(trace <= threshLow)  = 0;

    state = fillmissing(state, 'previous');
    state(isnan(state)) = 0; % assume trace starts at baseline if undetermined

    binarized = logical(state);
end

function levels = detectVoltageLevels(trace, maxClusters, minCountFrac)
% Histogram-peak clustering to find baseline + distinct event levels.
%
% IMPORTANT: MATLAB's findpeaks (like most peak-finders) never flags the
% first or last element of an array as a peak, since it has no neighbor
% on one side to compare against. If a channel's baseline sits exactly at
% the trace's global min/max (no noise pushing past it), its histogram
% bin lands at the very edge and would silently be missed. We zero-pad
% the histogram counts on both sides before peak-finding to avoid this.

    n = length(trace);
    range_ = max(trace) - min(trace);
    if range_ == 0
        levels = mean(trace);
        return
    end

    nBins = 200;
    [counts, edges] = histcounts(trace, nBins);
    binCenters = edges(1:end-1) + diff(edges)/2;

    paddedCounts = [0, counts, 0];
    [~, pkLocsPadded] = findpeaks(double(paddedCounts));
    pkLocs = pkLocsPadded - 1; % undo the padding offset
    pkLocs = pkLocs(pkLocs >= 1 & pkLocs <= nBins);

    % Filter out tiny spurious peaks (e.g. transition/ringing noise)
    pkLocs = pkLocs(counts(pkLocs) >= minCountFrac * n);

    if isempty(pkLocs)
        levels = [min(trace), max(trace)];
        return
    end

    % Keep the top maxClusters peaks by count
    [~, order] = sort(counts(pkLocs), 'descend');
    pkLocs = pkLocs(order(1:min(maxClusters, length(order))));
    candidateLevels = sort(binCenters(pkLocs));

    % Merge candidate levels that are too close together
    minGapFrac = 0.1;
    levels = candidateLevels(1);
    for i = 2:length(candidateLevels)
        if (candidateLevels(i) - levels(end)) > minGapFrac * range_
            levels(end+1) = candidateLevels(i); %#ok<AGROW>
        end
    end
end