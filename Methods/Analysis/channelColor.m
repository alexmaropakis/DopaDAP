function color = channelColor(channel)
% channelColor  One consistent color per channel across every figure, taken
% from dopaPalette: the animal's own behavior in pink, stim in blue. The two
% lick spouts get the dark and light shade of the behavior hue, so a licking
% session reads the same way a lever session does.

arguments
    channel string
end

palette = dopaPalette();
name = lower(char(channel));

if contains(name, 'led') || contains(name, 'laser')
    color = palette.stim.dark;
elseif contains(name, 'lever') || contains(name, 'lickleft')
    color = palette.behavior.dark;
elseif contains(name, 'lick')
    color = palette.behavior.light;
else
    color = palette.neutral.dark;
end

end
