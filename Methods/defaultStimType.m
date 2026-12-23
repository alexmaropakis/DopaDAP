function stimType = defaultStimType(info)
% defaultStimType  Which stim type to pre-check in the setup dialog, from what
% the filename says and which cohort the animal belongs to.
%
% A filename carries the stim COLOR when it carries anything at all ('5mWred'),
% but never the device. The cohort supplies the rest:
%
%   dopa_rew_40_2   blue laser
%   dopa_rew_*      blue LED
%   anything else   whatever color the filename names, driven by an LED
%
% The filename wins where the two disagree, since it is the record of that
% particular session rather than of the cohort. A name with no stim tokens at
% all -- no power, no pulse duration, no delay -- is a baseline session, and
% pre-checks nothing.
%
% This is only the dialog's starting point; every box stays editable.
%
% INPUT
%   info - from parseSessionName
%
% OUTPUT
%   stimType - a field name of sessionChannelMap's opto struct, or '' for none

arguments
    info struct
end

stimType = '';
if isempty(info.power_mW) && isempty(info.pulseDuration_ms) && isempty(info.delay_ms)
    return
end

color  = info.color;
device = 'LED';
if startsWith(lower(info.animal), 'dopa_rew')
    if isempty(color)
        color = 'blue';
    end
    if strcmpi(info.animal, 'dopa_rew_40_2')
        device = 'Laser';
    end
end

if ~isempty(color)
    stimType = [color device];
end

end
