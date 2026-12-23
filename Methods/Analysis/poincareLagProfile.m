function [lags, ratio, sd1, sd2, pairs] = poincareLagProfile(values, adjacent, options)
% poincareLagProfile  SD1/SD2 swept across time delays, not just the next event.
%
% The usual return plot pairs each value with the very next one, which is one
% delay out of many: a series can look independent at lag 1 and still be
% strongly structured at lag 3. Sweeping the delay is the fix Fishman et al.
% (J Appl Physiol 2012) argue for, and it matters most for exactly the kind of
% plot these sessions produce -- several clusters rather than one cloud, where
% the lag-1 descriptors summarise a shape they do not really fit.
%
% The ratio is what is swept, because it is scale-free:
%
%     SD1/SD2 = sqrt((1 - r_m) / (1 + r_m))
%
% in the lag-m correlation r_m. At 1 the values m apart are unrelated. A DIP
% below 1 means values m apart resemble each other more than neighbours do --
% a repeating structure with that period. A rise above 1 means they alternate.
%
% INPUTS
%   values   - the series (raw units; logged here, as everywhere else)
%   adjacent - whether each value's successor in the series is also its
%              successor in time
%
% OPTIONS
%   maxLag   - how many delays to sweep
%   minPairs - a lag with fewer genuine pairs than this reports NaN
%
% OUTPUTS
%   lags, ratio, sd1, sd2 - one entry per delay (NaN where too few pairs)
%   pairs                 - how many genuine pairs each lag rested on

arguments
    values double
    adjacent logical
    options.maxLag double = 20
    options.minPairs double = 10
end

positive  = values > 0;
logValues = log10(values(positive));
adjacent  = adjacent(positive) & [positive(2:end); false];

lags  = (1:options.maxLag)';
sd1   = nan(size(lags));
sd2   = nan(size(lags));
pairs = zeros(size(lags));

for i = 1:numel(lags)
    pairStart = adjacentAtLag(adjacent, lags(i));
    pairs(i) = sum(pairStart);
    if pairs(i) >= options.minPairs
        [sd1(i), sd2(i)] = poincarePair(logValues, pairStart, lags(i));
    end
end

ratio = sd1 ./ sd2;

end
