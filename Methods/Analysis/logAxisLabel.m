function label = logAxisLabel(label)
% logAxisLabel  Mark an axis label as log-scaled, so a reader who glances at
% the label alone is not left to infer it from the tick spacing.
%
%   'Gap duration (s)' -> 'Gap duration (s, log_{10})'

arguments
    label (1,:) char
end

if endsWith(label, ')')
    label = [label(1:end-1) ', log_{10})'];
else
    label = [label ' (log_{10})'];
end

end
