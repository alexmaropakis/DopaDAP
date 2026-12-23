function history = rewardHistory(session, options)
% rewardHistory  Split a session's presses by whether they earned stim, and
% measure the intervals around the presses that earned it after a failure.
%
% A press is REWARDED when a stim pulse starts with it, within tolerance_s.
% That split is unambiguous on this rig: the measured press-to-stim latency is
% either ~0 ms or whole seconds away with nothing in between, so every
% tolerance from 5 to 100 ms labels exactly the same presses.
%
% Two conditions, by how many failed presses came first:
%
%   a  a rewarded press preceded by exactly one unrewarded press
%   b  a rewarded press preceded by exactly two unrewarded presses
%
% "Exactly", not "at least", so a and b are disjoint and can be compared as
% independent groups. Each needs a rewarded press before the run of failures,
% which is what fixes how long that run was.
%
% Two intervals per condition, both onset to onset and paired event by event:
%
%   pre   the interval INTO the rewarded press, from the last failed press --
%         how quickly the animal retried after getting nothing
%   post  the interval OUT of it, to whatever it did next -- whether finally
%         earning the stim changed the pace
%
% Events with no press after them are left out, so .pre and .post are always
% the same length and can go into a paired test.
%
% .pre and .post are WITHIN-BOUT: an event is kept only if both of its
% intervals are at most boutThreshold_s. An event whose "retry" took two
% minutes is a disengagement, not a retry, and a handful of them drag the
% median far enough to hide the effect entirely. .preAll and .postAll keep
% every event for the cases that want them.
%
% Nothing here is pooled or averaged: one call describes one session, and
% concatenating .a.pre across sessions is all an animal- or experiment-level
% version needs.
%
% INPUTS
%   session - as returned by loadSession.m
%
% OPTIONS
%   tolerance_s     - how close a stim onset must be to count as that press's
%   boutThreshold_s - an interval longer than this is a gap, not a retry
%   window_s        - half-width of the neighbourhood kept for the raster
%
% OUTPUT history
%   .a, .b      - one per condition: .pre .post .time_min .index .n
%                 (within-bout), .preAll .postAll .nAll (every event), and
%                 .relative, the neighbouring press times of each kept event
%                 relative to it
%   .rewarded   - logical, one per press
%   .nPresses, .nRewarded
%   .stimDuration_s - median pulse width, for shading the stim window

arguments
    session struct
    options.tolerance_s double = 0.010
    options.boutThreshold_s double = 2
    options.window_s double = 3
end

eventTable = session.eventTable;
press = sort(eventTable.onsetTime_s(ismember(eventTable.channel, session.params.behaviorSignals)));
stimRows = ismember(eventTable.channel, session.params.activeStim);
stim = sort(eventTable.onsetTime_s(stimRows));

history.tolerance_s = options.tolerance_s;
history.boutThreshold_s = options.boutThreshold_s;
history.window_s = options.window_s;
history.nPresses = numel(press);
history.stimDuration_s = NaN;
if any(stimRows)
    history.stimDuration_s = median(eventTable.duration_s(stimRows));
end

% Did a stim pulse start with this press?
history.rewarded = false(size(press));
for k = 1:numel(press)
    next = find(stim >= press(k) - options.tolerance_s, 1);
    history.rewarded(k) = ~isempty(next) && stim(next) - press(k) <= options.tolerance_s;
end
history.nRewarded = sum(history.rewarded);

% Walk the sequence once, labelling each rewarded press by the run of failures
% in front of it. Both conditions need a press after them for .post, and a
% rewarded press before the run to bound it, so the ends are skipped.
rewarded = history.rewarded;
isA = false(numel(press), 1);
isB = false(numel(press), 1);
for k = 3:numel(press)-1
    if ~rewarded(k) || rewarded(k-1)
        continue
    end
    if rewarded(k-2)
        isA(k) = true;
    elseif k >= 4 && rewarded(k-3)
        isB(k) = true;
    end
end

interval_s = [NaN; diff(press)]; % the interval INTO each press
history.a = describe(press, interval_s, isA, options);
history.b = describe(press, interval_s, isB, options);

end

function c = describe(press, interval_s, mask, options)
index = find(mask);
c.preAll  = interval_s(index);
c.postAll = interval_s(index + 1);
c.nAll    = numel(index);

% Both sides have to be a real retry for the pair to mean anything.
withinBout = c.preAll <= options.boutThreshold_s & c.postAll <= options.boutThreshold_s;
c.index    = index(withinBout);
c.n        = numel(c.index);
c.pre      = c.preAll(withinBout);
c.post     = c.postAll(withinBout);
c.time_min = press(c.index) / 60;
c.relative = arrayfun(@(k) press(abs(press - press(k)) <= options.window_s) - press(k), ...
    c.index, 'UniformOutput', false);
end
