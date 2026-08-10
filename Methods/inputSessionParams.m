function [Answer,Canceled] = inputSessionParams(sessionList,options)

arguments
    sessionList cell
    options.paradigm double = 1

    options.redLED logical = false
    options.blueLED logical = true
    options.redLaser logical = false
    options.blueLaser logical = false

    options.redLEDPower double = 1
    options.blueLEDPower double = 1
    options.redLaserPower double = 2
    options.blueLaserPower double = 2

    options.redLEDPulseDuration double = 500
    options.blueLEDPulseDuration double = 500
    options.redLaserPulseDuration double = 500
    options.blueLaserPulseDuration double = 500
end

Prompt = {'Session','Paradigm', ...
        'redLED','blueLED','redLaser','blueLaser', ...
        'redLEDPower','blueLEDPower', 'redLaserPower', 'blueLaserPower',...
        'redLEDPulseDuration','blueLEDPulseDuration','redLaserPulseDuration','blueLaserPulseDuration', ...
        'baseline'};

Formats(1,1).enable = 'inactive'; % SessionName, acts as a label
Formats(2,1).style = 'popupmenu'; % Behavior paradigm
Formats(2,1).type = 'list';
Formats(2,1).items = {'lever', 'licking'};
Formats(3,1).type = 'check'; % redLED?
Formats(4,1).type = 'check'; % blueLED?
Formats(5,1).type = 'check'; % redLaser?
Formats(6,1).type = 'check'; % blueLaser?
Formats(7,1).type = 'edit'; % red LED power
Formats(8,1).type = 'edit'; % blue LED power
Formats(9,1).type = 'edit'; % red laser power
Formats(10,1).type = 'edit'; % blue laser power
Formats(11,1).type = 'edit'; % red LED duration
Formats(12,1).type = 'edit'; % blue LED duration
Formats(13,1).type = 'edit'; % red laser duration
Formats(14,1).type = 'edit'; % blue laser duration
Formats(15,1).type = 'check'; % baseline / no opto -- behavior channels only

% Create initial answer
DefAns = cell(size(Prompt,1), length(sessionList));
for s = 1:length(sessionList)
    % Session name
    dirsplit = strsplit(sessionList{s},filesep);
    sessionName = dirsplit{end}; clear dirsplit;
    DefAns{1,s} = sessionName(1:end-13);

    % Pull paradigm/color/power/duration straight out of the filename so
    % the dialog opens pre-filled instead of relying on one blanket
    % default for every session (still overridable in the dialog).
    parsed = parseSessionFilename(sessionName);

    % Behavior parameters
    if ~isempty(parsed.paradigmIdx)
        DefAns{2,s} = parsed.paradigmIdx;
    else
        DefAns{2,s} = options.paradigm;
    end
    DefAns{3,s} = options.redLED;
    DefAns{4,s} = options.blueLED;
    DefAns{5,s} = options.redLaser;
    DefAns{6,s} = options.blueLaser;

    % Opto power/duration -- start from the function defaults, then
    % overwrite whichever fields the filename actually tells us about.
    % Device type (LED vs Laser) can't be recovered from the filename, so
    % when a color is found both of that color's fields get prefilled and
    % you pick the right one via the checkboxes above; when no color is
    % found (but a power/duration still was, e.g. the dopa_rew_x cohort)
    % all four fields get prefilled the same way.
    power = struct('redLED', options.redLEDPower, 'blueLED', options.blueLEDPower, ...
        'redLaser', options.redLaserPower, 'blueLaser', options.blueLaserPower);
    duration = struct('redLED', options.redLEDPulseDuration, 'blueLED', options.blueLEDPulseDuration, ...
        'redLaser', options.redLaserPulseDuration, 'blueLaser', options.blueLaserPulseDuration);

    if ~isempty(parsed.power) || ~isempty(parsed.durationMs)
        if isempty(parsed.color)
            fieldsToFill = {'redLED','blueLED','redLaser','blueLaser'};
        else
            fieldsToFill = {[parsed.color 'LED'], [parsed.color 'Laser']};
        end
        for i = 1:length(fieldsToFill)
            fld = fieldsToFill{i};
            if ~isempty(parsed.power)
                power.(fld) = parsed.power;
            end
            if ~isempty(parsed.durationMs)
                duration.(fld) = parsed.durationMs;
            end
        end
    end

    DefAns{7,s}  = num2str(power.redLED);
    DefAns{8,s}  = num2str(power.blueLED);
    DefAns{9,s}  = num2str(power.redLaser);
    DefAns{10,s} = num2str(power.blueLaser);

    DefAns{11,s} = num2str(duration.redLED);
    DefAns{12,s} = num2str(duration.blueLED);
    DefAns{13,s} = num2str(duration.redLaser);
    DefAns{14,s} = num2str(duration.blueLaser);

    % Baseline / no opto: pre-checked only when the filename gave us no
    % opto info at all -- e.g. 'dopa_Rew_40_2_251215.mat'.
    DefAns{15,s} = isempty(parsed.power) && isempty(parsed.durationMs);
end
DefAns = cell2struct(DefAns,Prompt,1);
Prompt = repmat(Prompt',1,2);

% Create inputsdlg
Title = 'Enter session params';
Options.AlignControls = 'on';
Options.CreateFcn = @(~,~,handles)celldisp(get(handles,'type'));
Options.DeleteFcn = @(~,~,handles)celldisp(get(handles,'type'));
[Answer,Canceled] = inputsdlg(Prompt,Title,Formats,DefAns,Options);

end

function parsed = parseSessionFilename(sessionName)
% parseSessionFilename  Pull paradigm/color/power/duration/delay tokens out
% of a session name, e.g. 'SL431_260624_lever_1mWred_500ms_0delay_062426001'
% or 'dopa_rew_40_2_251209_2mW_500ms_0delay_120925001'. Returns [] / '' for
% anything it can't find; never errors on an unparseable name.

paradigmOptions = {'lever', 'licking'};
paradigmMatch = regexpi(sessionName, 'lever|licking', 'match', 'once');
parsed.paradigmIdx = find(strcmpi(paradigmOptions, paradigmMatch), 1);

% Power (mW), with an optional color right after it, e.g. '1mWred', '05mw'.
powerTok = regexpi(sessionName, '(?<digits>\d+)mw(?<color>red|blue)?', 'names', 'once');
if isempty(fieldnames(powerTok))
    parsed.power = [];
    parsed.color = '';
else
    parsed.power = decodeLeadingZeroDigits(powerTok.digits);
    parsed.color = lower(powerTok.color);
end

% Pulse duration, e.g. '500ms', '1s'. 's' (not 'ms') means seconds.
durationTok = regexpi(sessionName, '(?<digits>\d+)(?<unit>ms|s)', 'names', 'once');
if isempty(fieldnames(durationTok))
    parsed.durationMs = [];
else
    parsed.durationMs = str2double(durationTok.digits);
    if strcmpi(durationTok.unit, 's')
        parsed.durationMs = parsed.durationMs * 1000;
    end
end

% Delay, e.g. '0delay'. Parsed for completeness but not currently wired to
% any dialog field -- nothing downstream in the codebase consumes it yet.
delayTok = regexpi(sessionName, '(?<digits>\d+)delay', 'names', 'once');
if isempty(fieldnames(delayTok))
    parsed.delay = [];
else
    parsed.delay = str2double(delayTok.digits);
end

end

function value = decodeLeadingZeroDigits(digits)
% A leading zero means the remaining digits are the decimal part, e.g.
% '05' -> 0.5, '025' -> 0.25. Otherwise the digits are the value as-is.
if length(digits) > 1 && digits(1) == '0'
    value = str2double(['0.', digits(2:end)]);
else
    value = str2double(digits);
end
end
