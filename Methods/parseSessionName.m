function info = parseSessionName(sessionName)
% parseSessionName  Read a session's parameters out of its name, so nothing
% but the stim type has to be typed into a dialog.
%
% Naming convention:
%   <animal>_<YYMMDD>_<paradigm>_<power>mW[color]_<pulse duration>_<delay>delay_<recordingID>
%   e.g. SL431_260713_lever_5mWred_100ms_0delay_071326001
%        Dopa_rew_40_3_260715_lever_05mw_500ms_0delay_071426001
%
% The animal name may itself contain underscores, so the 6-digit date is what
% marks where it ends -- that token is the one piece a name must have. Every
% token after it is optional and order-independent (each is recognized by its
% own suffix), and anything missing comes back empty rather than erroring.
%
% OUTPUT info
%   name, animal, dateStr, date (datetime), paradigm ('lever'|'licking'|''),
%   power_mW, pulseDuration_ms, delay_ms, color ('red'|'blue'|'')

arguments
    sessionName (1,:) char
end

info = struct('name', sessionName, 'animal', '', 'dateStr', '', 'date', NaT, ...
    'paradigm', '', 'power_mW', [], 'pulseDuration_ms', [], 'delay_ms', [], 'color', '');

tokens  = strsplit(sessionName, '_');
dateIdx = find(~cellfun('isempty', regexp(tokens, '^\d{6}$', 'once')), 1);
if isempty(dateIdx) || dateIdx == 1
    error(['parseSessionName: "%s" has no <animal>_<YYMMDD> prefix -- rename it to ', ...
        'the convention above so its parameters can be read automatically.'], sessionName);
end

% Lowercased: the same animal is typed both 'dopa_Rew_40_2' and
% 'dopa_rew_40_2', and every cohort figure groups on this name.
info.animal  = lower(strjoin(tokens(1:dateIdx-1), '_'));
info.dateStr = tokens{dateIdx};
info.date    = datetime(info.dateStr, 'InputFormat', 'yyMMdd');

for i = dateIdx+1:numel(tokens)
    token = tokens{i};

    if any(strcmpi(token, {'lever','licking'}))
        info.paradigm = lower(token);
        continue
    end

    % Power, with the color optionally tacked on: '5mWred', '05mw', '2mW'
    match = regexpi(token, '^(?<power>\d+)mw(?<color>red|blue)?', 'names', 'once');
    if ~isempty(match)
        info.power_mW = decodeLeadingZero(match.power);
        info.color    = lower(match.color);
        continue
    end

    % Pulse duration: '500ms' or '1s'
    match = regexpi(token, '^(?<value>\d+)(?<unit>ms|s)$', 'names', 'once');
    if ~isempty(match)
        info.pulseDuration_ms = str2double(match.value);
        if strcmpi(match.unit, 's')
            info.pulseDuration_ms = info.pulseDuration_ms * 1000;
        end
        continue
    end

    % Delay: '0delay' -- sometimes run together with the recording ID
    match = regexpi(token, '^(?<value>\d+)delay', 'names', 'once');
    if ~isempty(match)
        info.delay_ms = str2double(match.value);
    end
end

end

function value = decodeLeadingZero(digits)
% A leading zero means the rest is the decimal part: '05' -> 0.5, '025' -> 0.25
if numel(digits) > 1 && digits(1) == '0'
    value = str2double(['0.', digits(2:end)]);
else
    value = str2double(digits);
end
end
