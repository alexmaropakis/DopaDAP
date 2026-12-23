function map = sessionChannelMap()
% sessionChannelMap  Single source of truth for the Plexon AI wiring. This is
% the only file to edit if the rig is rewired.
%
%   behavior.<paradigm>.<signal> - the behavior line(s) that paradigm records
%   sync.<paradigm>              - that paradigm's rig sync pulse. Finding one
%                                  paradigm's sync inside another paradigm's
%                                  recording is what flags two overlapping
%                                  sessions (see trimSession.m)
%   opto.<stimType>              - one line per selectable stim type

% Behavior
map.behavior.lever.lever       = 'AI07';
map.behavior.licking.lickLeft  = 'AI03';
map.behavior.licking.lickRight = 'AI04';

% Sync pulse, per rig
map.sync.lever   = 'AI08';
map.sync.licking = 'AI05';

% Stim
map.opto.redLED    = 'AI02';
map.opto.blueLED   = 'AI06';
map.opto.blueLaser = 'AI01';
map.opto.redLaser  = ''; % not wired yet -- fill in the AI channel once it is

end
