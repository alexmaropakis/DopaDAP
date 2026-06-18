function [timeLow, l] = assignTimeStamp(timeLow, timeHigh, idx_low, idx_high, lowFs)
    % assignTimeStamp Assign a low-rate system's samples a common timestamp from
    % a high-rate reference, using shared sync pulses as anchors.
    %
    %   This is the canonical fill function from the Sabatini lab loadSessions
    %   pipeline, reused unchanged so output stays compatible. Each matched
    %   rising edge in the low-rate system is pinned to the reference time of the
    %   corresponding reference edge; samples between pulses are filled at the
    %   low system's own sampling interval, and samples after the last pulse are
    %   extrapolated.
    %
    %   Inputs:
    %     timeLow   preallocated time vector for the low-rate system
    %     timeHigh  already-assigned time vector of the reference system
    %     idx_low   rising-edge indices in the low-rate system (from first common)
    %     idx_high  rising-edge indices in the reference system (from first common)
    %     lowFs     sampling rate of the low-rate system
    %
    %   Outputs:
    %     timeLow   filled common-time vector
    %     l         number of matched pulses used

    idx_prev_low = 0;
    l = min([length(idx_high), length(idx_low)]);
    for i = 1:l
        % Sync the time using the rising edge of the current sync pulse
        timeLow(idx_low(i)) = timeHigh(idx_high(i));
        % Fill in time between two pulses
        if idx_prev_low < idx_low(i)
            timeLow(idx_prev_low+1 : idx_low(i)) = ...
                timeLow(idx_low(i)) + (1/lowFs)*(idx_prev_low-idx_low(i)+1 :1: 0);
        end
        % Fill in time after the last matched pulse
        if i == l
            timeLow(idx_low(i):end) = ...
                timeLow(idx_low(i)) + (1/lowFs)*(0 :1: length(timeLow)-idx_low(i));
        end
        idx_prev_low = idx_low(i);
    end
end
