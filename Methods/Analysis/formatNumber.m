function text = formatNumber(value, decimals)
% formatNumber  A dash rather than NaN for something a session simply does not
% have, like the stim interval of a session that delivered no stim.

arguments
    value double
    decimals double = 2
end

if isnan(value)
    text = '--';
else
    text = sprintf('%.*f', decimals, value);
end

end
