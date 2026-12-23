function palette = dopaPalette()
% dopaPalette  The colors every DopaDAP figure draws from, taken from the
% original LeverPress analysis: pink for the animal's own behavior, light blue
% for the laser, green for gaps/pulse duration, purple for measures built from
% two of those. Each comes as a dark/light pair; the light one is the same hue
% halfway to white, which is how a 0.5-alpha bar reads on a white background.

palette.behavior = shade([0.95 0.20 0.60]);  % lever presses, licks
palette.stim     = shade([0.40 0.75 1.00]);  % LED / laser
palette.gap      = shade([0.30 0.75 0.40]);  % inter-bout gaps, pulse duration
palette.ratio    = shade([0.60 0.45 0.80]);  % measures built from two of the above
palette.neutral  = shade([0.45 0.45 0.48]);

end

function pair = shade(color)
pair.dark  = color;
pair.light = color + 0.5 * (1 - color);
end
