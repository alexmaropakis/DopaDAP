function [eventTable, bounds] = extractEvents(matFile, channels, options)
% extractEvents  Turn the Plexon AI voltage traces of one recording into
% discrete on/off events by Schmitt (hysteresis) thresholding.
%
% INPUTS
%   matFile  - the session's Plexon .mat
%   channels - struct mapping signal name -> AI channel, e.g. .lever = 'AI07'
%              (built by loadSession.m from sessionChannelMap.m)
%
% OPTIONS
%   threshFrac   - Schmitt low/high thresholds as a fraction of pulse height
%   snrFactor    - a pulse must clear the channel's own noise floor by this
%                  many multiples to count as signal
%   minAmplitude - absolute pulse height floor, for lines quiet enough that
%                  their noise floor alone would let drift through
%   minDuration_s- events shorter than this are dropped
%   plotChannels - draw each trace with its thresholds and detected edges
%
% OUTPUTS
%   eventTable - one row per event, time-sorted, with times in both seconds
%                and minutes
%   bounds     - [start, end] of the raw recording in seconds

arguments
    matFile (1,:) char
    channels struct
    options.threshFrac (1,2) double = [0.3 0.7]
    options.snrFactor double = 10
    options.minAmplitude double = 50
    options.minDuration_s double = 0.002
    options.plotChannels logical = false
end

variables = whos('-file', matFile);
available = {variables.name};

signals = fieldnames(channels);
perChannel = cell(numel(signals), 1);
tStart = Inf;
tEnd   = -Inf;

for i = 1:numel(signals)
    signal  = signals{i};
    channel = channels.(signal);

    if isempty(channel)
        warning('extractEvents: %s has no AI channel assigned in sessionChannelMap -- skipped.', signal);
        continue
    end
    if ~ismember(channel, available)
        warning('extractEvents: %s (%s) is not in the recording -- skipped.', signal, channel);
        continue
    end

    data  = load(matFile, channel, [channel '_ts'], [channel '_ts_step']);
    trace = data.(channel)(:)';
    t0    = data.([channel '_ts']);
    dt    = data.([channel '_ts_step']);

    % Track the full span of the recording whether or not this channel ends
    % up contributing events.
    tStart = min(tStart, t0);
    tEnd   = max(tEnd, t0 + (numel(trace)-1) * dt);

    [onsets, offsets, detection] = detectPulses(trace, ...
        max(round(options.minDuration_s/dt), 1), options.threshFrac, ...
        options.snrFactor, options.minAmplitude);

    fprintf('   %-10s %s: %5d event(s), amplitude %.1f, noise %.2f\n', ...
        signal, channel, numel(onsets), detection.amplitude, detection.noise);

    if options.plotChannels
        plotChannelTrace(trace, t0, dt, onsets, offsets, detection, signal, channel);
    end
    if isempty(onsets)
        continue
    end

    % An event spans the whole of its last high sample, so its offset is the
    % start of the following sample -- that makes offset minus onset the real
    % pulse width (a 500 ms pulse measures 500 ms, not 499).
    onsetTime_s  = t0 + (onsets(:)  - 1) * dt;
    offsetTime_s = t0 + offsets(:) * dt;
    peakVoltage  = arrayfun(@(a,b) max(trace(a:b) - detection.baseline), onsets(:), offsets(:));

    perChannel{i} = table(repmat(string(signal), numel(onsets), 1), ...
        onsetTime_s, offsetTime_s, offsetTime_s - onsetTime_s, ...
        onsetTime_s/60, offsetTime_s/60, ...
        peakVoltage, repmat(1/dt, numel(onsets), 1), ...
        'VariableNames', {'channel','onsetTime_s','offsetTime_s','duration_s', ...
                          'onsetTime_min','offsetTime_min','peakVoltage','Fs_Hz'});
end

eventTable = vertcat(perChannel{:});
if isempty(eventTable)
    eventTable = emptyEventTable();
else
    eventTable = sortrows(eventTable, 'onsetTime_s');
end

if isinf(tStart)
    bounds = [0 0]; % nothing was loaded at all
else
    bounds = [tStart, tEnd];
end

end

function [onsets, offsets, detection] = detectPulses(trace, minSamples, threshFrac, snrFactor, minAmplitude)
% detectPulses  Schmitt-trigger pulse detection on one trace.
%
% Baseline is the median (every line here idles at baseline far more than half
% the recording) and the noise floor is its MAD, which makes "does this line
% carry any signal at all?" a scale-free question: an idle line returns zero
% events instead of thousands of noise crossings, without needing a
% per-channel voltage threshold. Pulse height is then measured as the median
% of the samples that clear that floor, so a single stray spike cannot drag
% the thresholds up and hide the real pulses underneath them.

baseline  = median(trace);
deviation = trace - baseline;
noise     = 1.4826 * median(abs(deviation));

% Pulses may ride above or below baseline; follow whichever side swings
% further so an inverted line is handled identically.
if max(deviation) >= -min(deviation)
    polarity = 1;
else
    polarity = -1;
end
excursion = polarity * deviation;

floorLevel = max(snrFactor * noise, minAmplitude);
inPulse    = excursion > floorLevel;
detection  = struct('baseline', baseline, 'noise', noise, 'polarity', polarity, ...
    'amplitude', 0, 'threshLow', NaN, 'threshHigh', NaN);

if sum(inPulse) < minSamples
    onsets = []; offsets = [];
    return
end

detection.amplitude  = median(excursion(inPulse));
detection.threshLow  = threshFrac(1) * detection.amplitude;
detection.threshHigh = threshFrac(2) * detection.amplitude;

% Hysteresis: go HIGH above threshHigh, and only come back down below
% threshLow. In between, hold the previous state -- that is what makes this
% immune to noise riding on a single fixed threshold.
state = nan(1, numel(excursion));
state(excursion >= detection.threshHigh) = 1;
state(excursion <= detection.threshLow)  = 0;
state = fillmissing(state, 'previous');
state(isnan(state)) = 0; % trace started mid-air: assume baseline

edges   = diff([0, state, 0]);
onsets  = find(edges == 1);
offsets = find(edges == -1) - 1;

keep    = (offsets - onsets + 1) >= minSamples;
onsets  = onsets(keep);
offsets = offsets(keep);

end

function plotChannelTrace(trace, t0, dt, onsets, offsets, detection, signal, channel)
% Diagnostic view of what the thresholds did to one raw trace.
t = t0 + (0:numel(trace)-1) * dt;
figure('Name', sprintf('%s (%s)', signal, channel), 'Color', 'w');
plot(t, trace, 'Color', [0.4 0.4 0.4]); hold on;
yline(detection.baseline, 'k:', 'baseline');
yline(detection.baseline + detection.polarity * detection.threshLow,  'b--', 'threshLow');
yline(detection.baseline + detection.polarity * detection.threshHigh, 'm--', 'threshHigh');
xline(t0 + (onsets-1)*dt,  'g');
xline(t0 + (offsets-1)*dt, 'r');
title(sprintf('%s (%s): %d event(s)', signal, channel, numel(onsets)));
xlabel('Time (s)'); ylabel('Voltage');
end

function eventTable = emptyEventTable()
% Same columns as a populated table, so callers never have to special-case
% "this session had no events at all".
eventTable = table(strings(0,1), zeros(0,1), zeros(0,1), zeros(0,1), ...
    zeros(0,1), zeros(0,1), zeros(0,1), zeros(0,1), ...
    'VariableNames', {'channel','onsetTime_s','offsetTime_s','duration_s', ...
                      'onsetTime_min','offsetTime_min','peakVoltage','Fs_Hz'});
end
