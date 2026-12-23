function [isControl, label] = controlSplit(animals, controlAnimal)
% controlSplit  Which of these animals is the control, matched case-insensitively.
%
% The cohort figures hold the control out of their bars and statistics and draw
% it as a reference marker instead. It is one animal, so it cannot carry a test
% of its own -- what it can do is show whether the experimental animals sit
% anywhere near an animal the stim did not reinforce.
%
% INPUTS
%   animals       - string array of animal names
%   controlAnimal - the control's name, or '' for no control
%
% OUTPUTS
%   isControl - logical, one per animal
%   label     - the control's name as it appears in the data, or '' if absent

arguments
    animals string
    controlAnimal (1,:) char = ''
end

isControl = false(size(animals));
label = '';
if isempty(controlAnimal)
    return
end

isControl = lower(animals) == lower(string(controlAnimal));
if any(isControl)
    found = animals(isControl);
    label = char(found(1));
end

end
