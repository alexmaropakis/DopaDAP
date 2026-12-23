function parts = stimSettings(info)
% stimSettings  The stim settings a filename carried, as display strings:
% power, pulse duration and delay, in that order, leaving out whatever the
% filename did not name. Callers join them however their own label needs.
%
% INPUT
%   info - from parseSessionName, or any struct with .power_mW,
%          .pulseDuration_ms and .delay_ms

parts = {};
if ~isempty(info.power_mW);         parts{end+1} = sprintf('%g mW', info.power_mW); end
if ~isempty(info.pulseDuration_ms); parts{end+1} = sprintf('%g ms', info.pulseDuration_ms); end
if ~isempty(info.delay_ms);         parts{end+1} = sprintf('%g ms delay', info.delay_ms); end

end
