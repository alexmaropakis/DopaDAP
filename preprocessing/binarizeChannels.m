function bin = binarizeChannels(raw, channelNames, methods, thresholds)
    % binarizeChannels Binarize selected analog channels by per-channel method.
    %
    %   bin = binarizeChannels(raw, channelNames, methods, thresholds) returns a
    %   table of binarized channels. Each channel is processed by its method:
    %
    %     'schmitt'   hysteresis threshold using thresholds(i,:) = [high low].
    %                 State goes high at high and low at low, holding between, so
    %                 noise around an edge produces no spurious transitions.
    %     'midpoint'  scale-independent threshold halfway between the 5th and
    %                 95th percentile, for a clean digital line of unknown range.
    %     'none'      channel is left analog and omitted from the bin table.
    %
    %   Inputs:
    %     raw           table from concatRawMat
    %     channelNames  string array of channel names to process (subset of raw)
    %     methods       string array, same length, each 'schmitt'|'midpoint'|'none'
    %     thresholds    N-by-2 double, [high low] per channel. Used only by
    %                   'schmitt'. Put NaN NaN for channels not yet thresholded;
    %                   a 'schmitt' channel with NaN thresholds errors clearly so
    %                   an unfilled threshold is loud rather than silent.

    arguments
        raw table
        channelNames (1,:) string
        methods (1,:) string
        thresholds double
    end

    n = numel(channelNames);
    assert(numel(methods) == n, 'methods must match channelNames in length.');
    assert(size(thresholds,1) == n && size(thresholds,2) == 2, ...
        'thresholds must be N-by-2 ([high low] per channel).');

    binVars = {};
    binData = {};
    for i = 1:n
        name = char(channelNames(i));
        assert(ismember(name, raw.Properties.VariableNames), ...
            'Channel %s not present in raw table.', name);
        x = double(raw.(name));

        switch lower(char(methods(i)))
            case 'schmitt'
                hi = thresholds(i,1);
                lo = thresholds(i,2);
                assert(~any(isnan([hi lo])), ...
                    ['%s: schmitt method requires thresholds. Set the [high low] ' ...
                     'row for this channel in the thresholds input.'], name);
                b = schmitt(x, hi, lo);
            case 'midpoint'
                b = midpointThreshold(x);
            case 'none'
                b = [];
            otherwise
                error('binarizeChannels:UnknownMethod', ...
                    '%s: unknown method "%s".', name, char(methods(i)));
        end

        if ~isempty(b)
            binVars{end+1} = name; %#ok<AGROW>
            binData{end+1} = double(b); %#ok<AGROW>
        end
    end

    assert(~isempty(binVars), 'No channels were binarized; check methods.');
    bin = table(binData{:}, 'VariableNames', binVars);
end

function out = schmitt(x, highThresh, lowThresh)
    % schmitt Hysteresis (Schmitt) binarization of an analog channel.
    out = false(size(x));
    state = false;
    for i = 1:numel(x)
        if x(i) >= highThresh
            state = true;
        elseif x(i) <= lowThresh
            state = false;
        end
        out(i) = state;
    end
end

function out = midpointThreshold(x)
    % midpointThreshold Scale-independent binarization for a clean digital line.
    x = double(x);
    lo = prctile(x, 5);
    hi = prctile(x, 95);
    out = x > (lo + hi) / 2;
end
