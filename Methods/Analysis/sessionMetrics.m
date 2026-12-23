function metrics = sessionMetrics(session, boutThreshold_s, options)
% sessionMetrics  Everything the session figures measure, worked out once so
% all three of them describe the session the same way.
%
% An interval runs from one event's offset to the next one's onset, dated by
% the event that ends it. It comes in two forms, used for different things:
%
%   ipiAll_s  every interval, for the log-scale distributions. Their point is
%             the bimodality -- a motor-burst peak well under a second and a
%             separate pause peak seconds later -- and cutting the long tail
%             off hides half of it.
%   ipi_s     within-bout intervals only (<= boutThreshold_s), for the
%             scatters, medians and rates, where a handful of minutes-long
%             pauses would otherwise swamp the working pace.
%
% The gaps (> boutThreshold_s) are the rest, and get their own panel.
%
% ipiAdjacent / isiAdjacent mark which within-bout intervals were genuinely
% followed by another one. Dropping the gaps closes the series up, so interval
% i and i+1 of the SHORTENED series were often not consecutive at all. Anything
% that pairs an interval with the next one -- the return plots, SD1 and SD2 --
% has to know the difference, or it measures a sequence that never happened.
%
% The 2 s default is a convention, not a fitted value, and is deliberately the
% same for every animal: scoring each animal by its own threshold would make
% them incomparable. It sits just past the last dip in this cohort's pooled
% inter-response times (~1.7 s, between the 0.7 s and 1.9 s modes), which
% plotExperiment re-checks against pooled data.
%
% burstFraction is the share of PRESSES inside a burst, a burst being two or
% more presses closer together than burstThreshold_s. It differs from the bout
% threshold in three ways, all deliberate:
%
%   - it counts presses, not intervals: a burst of k presses contributes k
%     presses but only k-1 short intervals.
%   - it uses inter-RESPONSE times, onset to onset, which is what the bout
%     literature means and what makes a burst a rate of pressing.
%   - its threshold is its own and much shorter. Bursts are sub-second motor
%     chunks -- automaticity, the animal pumping the lever as one action --
%     while 2 s separates working from pausing. In this cohort's pooled
%     inter-response times the two are separate troughs, ~0.4 s and ~1.7 s.
%
% irtAll_s is that onset-to-onset convention, which the pooled bout-criterion
% fit in plotExperiment works on. It differs from ipiAll_s by the duration of
% the press in between: a 400 ms hold is a fifth of a 2 s criterion.
%
% postStim_s is the time from a stim going off to the next press starting --
% the one measure that crosses the two channels, and the one that says whether
% stim actually brought the animal back to the lever. It is split the same way
% as the intervals: postStimAll_s keeps every latency, postStim_s keeps only
% the within-bout ones. A latency of four minutes is the animal walking away,
% not a response to the stim, and it has no business in a return plot.
%
% INPUTS
%   session         - as returned by loadSession.m
%   boutThreshold_s - idle time longer than this is a gap, not an interval
%
% OPTIONS
%   burstThreshold_s - presses closer together than this are one burst

arguments
    session struct
    boutThreshold_s double = 2
    options.burstThreshold_s double = 0.5
end

eventTable = session.eventTable;
metrics.boutThreshold_s = boutThreshold_s;
metrics.burstThreshold_s = options.burstThreshold_s;
metrics.tEnd_min = session.params.window_s(2) / 60;
metrics.window_s = session.params.window_s;

behaviorChannels = presentChannels(eventTable, session.params.behaviorSignals);
stimChannels     = presentChannels(eventTable, session.params.activeStim);
metrics.behaviorChannels = behaviorChannels;
metrics.stimChannels     = stimChannels;
metrics.channels = [behaviorChannels; stimChannels];
if isempty(behaviorChannels)
    metrics.behavior = eventsOf(eventTable, strings(0,1));
    return
end

metrics.behavior     = eventsOf(eventTable, behaviorChannels(1));
metrics.stim         = eventsOf(eventTable, stimChannels);
metrics.behaviorName = channelDisplayName(behaviorChannels(1));
metrics.noun         = behaviorNouns(behaviorChannels(1));
metrics.stimName     = 'Stim';
if ~isempty(stimChannels)
    metrics.stimName = channelDisplayName(stimChannels(1));
end

[metrics.ipiAll_s, metrics.ipiAllTime_min] = intervals(metrics.behavior);
metrics.irtAll_s = diff(metrics.behavior.onset);
[metrics.postStimAll_s, metrics.postStimAllTime_min] = latencyTo(metrics.stim.offset, metrics.behavior.onset);
[metrics.isiAll_s, metrics.isiAllTime_min] = intervals(metrics.stim);

withinBout = metrics.ipiAll_s <= boutThreshold_s;
metrics.ipi_s       = metrics.ipiAll_s(withinBout);
metrics.ipiTime_min = metrics.ipiAllTime_min(withinBout);
metrics.ipiAdjacent = stillAdjacent(withinBout);
metrics.gap_s       = metrics.ipiAll_s(~withinBout);
metrics.gapTime_min = metrics.ipiAllTime_min(~withinBout);

stimWithinBout = metrics.isiAll_s <= boutThreshold_s;
metrics.isi_s       = metrics.isiAll_s(stimWithinBout);
metrics.isiTime_min = metrics.isiAllTime_min(stimWithinBout);
metrics.isiAdjacent = stillAdjacent(stimWithinBout);

postStimWithinBout = metrics.postStimAll_s <= boutThreshold_s;
metrics.postStim_s       = metrics.postStimAll_s(postStimWithinBout);
metrics.postStimTime_min = metrics.postStimAllTime_min(postStimWithinBout);
metrics.postStimAdjacent = stillAdjacent(postStimWithinBout);

[metrics.inBurst, metrics.burstSizes] = burstMembership(metrics.behavior.onset, ...
    options.burstThreshold_s);
metrics.burstFraction = mean(metrics.inBurst);

end

function channels = presentChannels(eventTable, names)
channels = string(names(:));
channels = channels(arrayfun(@(c) any(eventTable.channel == c), channels));
end

function events = eventsOf(eventTable, channels)
% Onsets, offsets and durations of every event on the given channel(s), in
% time order -- for licking that pools both spouts into one behavior stream.
rows = ismember(eventTable.channel, channels);
[events.onset, order] = sort(eventTable.onsetTime_s(rows));
offsets = eventTable.offsetTime_s(rows);
events.offset = offsets(order);
events.duration_s = events.offset - events.onset;
end

function [interval_s, time_min] = intervals(events)
if numel(events.onset) < 2
    interval_s = zeros(0,1); time_min = zeros(0,1);
    return
end
interval_s = events.onset(2:end) - events.offset(1:end-1);
time_min   = events.onset(2:end) / 60;
end

function [inBurst, sizes] = burstMembership(onset, threshold_s)
% Which events are in a burst, and how many events each burst holds.
%
% Two events closer together than the threshold are both in a burst, so an
% event qualifies if either the gap before it or the gap after it is short
% enough. A run of k such events is one burst of size k, which is why the sizes
% come from runs of short intervals rather than from the intervals themselves.
inBurst = false(size(onset));
sizes = zeros(0,1);
if numel(onset) < 2
    return
end

short = diff(onset) < threshold_s;
inBurst = [false; short] | [short; false];

edges = diff([false; short; false]);
first = find(edges == 1);
last  = find(edges == -1) - 1;
sizes = last - first + 2; % k short intervals in a row is k+1 events
end

function adjacent = stillAdjacent(kept)
% Of the intervals that were kept, which are still followed by the very next
% interval of the original series? True for kept(i) when kept(i+1) was kept
% too; false for the last one, which has nothing after it.
index = find(kept);
if isempty(index)
    adjacent = false(0,1);
    return
end
adjacent = [diff(index) == 1; false];
end

function [latency_s, time_min] = latencyTo(from_s, to_s)
% Time from each event in from_s to the next event in to_s. Events with
% nothing after them are dropped rather than counted as zero.
latency_s = zeros(0,1); time_min = zeros(0,1);
if isempty(from_s) || isempty(to_s)
    return
end
next = arrayfun(@(t) find(to_s > t, 1, 'first'), from_s, 'UniformOutput', false);
found = ~cellfun('isempty', next);
nextOnset = to_s(cell2mat(next(found)));
latency_s = nextOnset - from_s(found);
time_min  = from_s(found) / 60;
end

function nouns = behaviorNouns(channel)
% What this paradigm's events are called, in the forms the labels need.
name = lower(char(channel));
if contains(name, 'lever')
    nouns = struct('plural', 'Leverpresses', 'singular', 'Leverpress', ...
        'rate', 'Presses', 'interval', 'Inter-press interval');
elseif contains(name, 'lick')
    nouns = struct('plural', 'Licks', 'singular', 'Lick', ...
        'rate', 'Licks', 'interval', 'Inter-lick interval');
else
    nouns = struct('plural', 'Events', 'singular', 'Event', ...
        'rate', 'Events', 'interval', 'Inter-event interval');
end
end
