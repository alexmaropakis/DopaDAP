function displayName = channelDisplayName(channel)
% channelDisplayName  Semantic channel name -> plot label, e.g. 'blueLED' ->
% 'Blue LED'. Anything unmapped falls through unchanged.

arguments
    channel string
end

labels = struct('lever','Lever', 'lickLeft','Left Lick', 'lickRight','Right Lick', ...
    'redLED','Red LED', 'blueLED','Blue LED', 'redLaser','Red Laser', ...
    'blueLaser','Blue Laser', 'syncPulse','Sync Pulse');

name = char(channel);
if isfield(labels, name)
    displayName = labels.(name);
else
    displayName = name;
end

end
