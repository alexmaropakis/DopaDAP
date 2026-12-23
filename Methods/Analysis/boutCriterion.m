function fit = boutCriterion(irt_s, options)
% boutCriterion  Find where a bout ends, from the inter-response times.
%
% Pressing that comes in bursts is two processes, not one: a fast one that
% produces the presses inside a burst, and a slow one that decides when to
% start the next burst. Plotted as log-survivorship -- ln P(IRT > t) against t
% -- one process would be a straight line, and two give the broken stick: a
% steep limb from the fast process, a shallow one from the slow process.
%
% Both processes are fitted at once as a mixture of two exponentials
%
%     P(IRT > t) = (1-p) exp(-w t) + p exp(-l t)
%
% where w is the within-bout response rate, l is the rate of starting new
% bouts, and p is the share of pauses that are between bouts rather than
% within one. The criterion is the IRT at which the two components are equally
% likely to have produced it -- below it an interval is better explained as
% part of a burst, above it as a pause between bursts:
%
%     criterion = ln[ (1-p) w / (p l) ] / (w - l)
%
% The mixture is fitted by maximum likelihood (expectation-maximisation on the
% IRTs themselves), not by least squares on the survivor curve: that curve's
% long tail is a handful of intervals stretched across most of the x-axis, and
% fitting it directly lets those few points outvote the thousands that define
% the fast process. The broken-stick estimate is returned alongside as a sanity
% check; the two should land within a second or so of each other.
%
% Pool before calling this. A single session rarely has enough long IRTs to pin
% the shallow limb down, and the point of a criterion is that it is the same
% rule for every animal in the cohort.
%
% INPUT
%   irt_s - inter-response times in seconds, onset to onset, pooled
%
% OUTPUT
%   fit - .criterion_s   from the two-exponential mixture
%         .brokenStick_s from the two-line fit
%         .withinRate_w, .boutRate_l, .gapShare_p
%         .survival      .t and .fraction, the curve itself
%         .model         the fitted survivor function at .survival.t
%         .n             how many IRTs went in

arguments
    irt_s double
    options.maxPoints double = 4000  % points used for the broken-stick search
end

irt_s = sort(irt_s(irt_s > 0));
n = numel(irt_s);
fit = struct('criterion_s', NaN, 'brokenStick_s', NaN, 'withinRate_w', NaN, ...
    'boutRate_l', NaN, 'gapShare_p', NaN, 'n', n, ...
    'survival', struct('t', irt_s, 'fraction', []), 'model', []);
fit.survival.fraction = 1 - ((1:n)' - 0.5)/n;
if n < 50
    return
end

% Thin to an evenly spread set of points for the broken-stick search.
index = unique(round(linspace(1, n, min(n, options.maxPoints))));
fit.brokenStick_s = brokenStick(fit.survival.t(index), log(fit.survival.fraction(index)));

% Start from what the broken stick found -- the mean IRT either side of the
% break gives the two rates, the share above it gives p -- then let EM settle it.
isGap = irt_s > fit.brokenStick_s;
start = [1/mean(irt_s(~isGap)), 1/max(mean(irt_s(isGap)), eps), max(mean(isGap), 1e-3)];
[w, l, p] = fitMixture(irt_s, start);

fit.withinRate_w = w;
fit.boutRate_l   = l;
fit.gapShare_p   = p;
fit.model = (1-p)*exp(-w*fit.survival.t) + p*exp(-l*fit.survival.t);

if w > l && (1-p)*w > p*l
    fit.criterion_s = log(((1-p)*w) / (p*l)) / (w - l);
end

end

function breakpoint = brokenStick(t, logSurvivor)
% The split that a line either side fits best, over the middle of the data.
first = max(2, round(0.05*numel(t)));
last  = min(numel(t) - 2, round(0.95*numel(t)));
bestError = Inf;
breakpoint = NaN;
for k = round(linspace(first, last, min(200, last - first + 1)))
    err = lineError(t(1:k), logSurvivor(1:k)) + lineError(t(k+1:end), logSurvivor(k+1:end));
    if err < bestError
        bestError = err;
        breakpoint = t(k);
    end
end
end

function err = lineError(x, y)
if numel(x) < 3 || range(x) == 0
    err = Inf;
    return
end
err = sum((y - polyval(polyfit(x, y, 1), x)).^2);
end

function [w, l, p] = fitMixture(t, start)
% Maximum likelihood for a two-exponential mixture, by expectation-maximisation.
%
% Each step asks, for every IRT, how likely it is to have come from the slow
% process rather than the fast one (the E step), then re-estimates each
% process's rate from the IRTs weighted by that answer, and the mixing share
% from the weights themselves (the M step). Both steps are closed form for
% exponentials, so this needs nothing but base MATLAB and settles in a few
% dozen iterations.
w = start(1); l = start(2); p = min(max(start(3), 1e-3), 1 - 1e-3);

for iteration = 1:500
    fast = (1-p) * w * exp(-w*t);
    slow = p * l * exp(-l*t);
    responsibility = slow ./ max(fast + slow, realmin); % P(slow process | this IRT)

    previous = [w, l, p];
    p = mean(responsibility);
    l = sum(responsibility) / max(sum(responsibility .* t), realmin);
    w = sum(1 - responsibility) / max(sum((1 - responsibility) .* t), realmin);

    if max(abs([w, l, p] - previous) ./ previous) < 1e-8
        break
    end
end

if l > w % the labels are only meaningful with w as the faster process
    [w, l] = deal(l, w);
    p = 1 - p;
end
end
