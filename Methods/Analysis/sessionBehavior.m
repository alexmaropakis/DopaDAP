function b = sessionBehavior(session, boutThreshold_s)
% sessionBehavior  The behavioral measures of one session, as in the original
% LeverPress analysis: per-session means for summary panels, and every
% individual event (the *Events fields, in ms) for distributions.
%
% Intervals run offset -> onset and are kept only if <= boutThreshold_s.
%
%   nLever, nLaser    lever presses and laser events in the session
%   efficiency        laser events per lever press (%)
%   pulse_ms          mean measured laser pulse duration
%   ili_s             ILI: press offset -> next press onset
%   iliPost_s         ILI_post: offset of a laser-triggered press (laser onset
%                     within 10 ms of press onset, as in rewardHistory) ->
%                     next press onset
%   repress_ms        laser offset -> next press onset
%   pressDuration_ms  press onset -> offset
%   pressRate         presses / (last offset - first onset), per bout of >= 4
%                     presses, presses/s
%   pressSlope        slope of the cumulative press curve: least-squares fit
%                     of cumulative count against press time, presses/s
%
% Sessions with no presses come back as NaN / empty.

arguments
    session struct
    boutThreshold_s double = 2
end

b = struct('nLever', NaN, 'nLaser', NaN, 'efficiency', NaN, 'pulse_ms', NaN, ...
    'ili_s', NaN, 'iliPost_s', NaN, 'repress_ms', NaN, 'pressDuration_ms', NaN, ...
    'pressRate', NaN, 'pressSlope', NaN, 'iliEvents_ms', [], 'iliPostEvents_ms', [], ...
    'repressEvents_ms', [], 'pressDurEvents_ms', []);
m = sessionMetrics(session, boutThreshold_s);
if isempty(m.behaviorChannels)
    return
end
on = m.behavior.onset; off = m.behavior.offset;
laserOn = m.stim.onset;

b.nLever     = numel(on);
b.nLaser     = numel(laserOn);
b.efficiency = 100 * b.nLaser / b.nLever;
b.pulse_ms   = mean(m.stim.duration_s) * 1000;      % NaN without laser

triggered = arrayfun(@(t) any(abs(laserOn - t) <= 0.010), on(1:end-1));
iliPost = on([false; triggered]) - off([triggered; false]);

b.iliEvents_ms      = m.ipi_s * 1000;
b.iliPostEvents_ms  = iliPost(iliPost <= boutThreshold_s) * 1000;
b.repressEvents_ms  = m.postStim_s * 1000;
b.pressDurEvents_ms = m.behavior.duration_s * 1000;

b.ili_s            = mean(b.iliEvents_ms) / 1000;
b.iliPost_s        = mean(b.iliPostEvents_ms) / 1000;
b.repress_ms       = mean(b.repressEvents_ms);
b.pressDuration_ms = mean(b.pressDurEvents_ms);
b.pressRate        = mean(boutRates(on, off, boutThreshold_s));
if numel(on) >= 2
    fit = polyfit(on, (1:numel(on))', 1);
    b.pressSlope = fit(1);
end
end

function rates = boutRates(on, off, boutThreshold_s)
% Presses per second in each bout of at least four presses.
breaks = find(on(2:end) - off(1:end-1) > boutThreshold_s);
first = [1; breaks + 1];
last  = [breaks; numel(on)];
keep  = last - first >= 3;
rates = (last(keep) - first(keep) + 1) ./ (off(last(keep)) - on(first(keep)));
end
