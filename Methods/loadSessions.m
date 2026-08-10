function [] = loadSessions(sessionpath,options)

arguments
    sessionpath string
    % Data preprocessing params
    options.filterMethod string = 'threshold' % threshold = Schmitt Hysteresis thresholding
    % Channel params
    options.getConsecutive logical = true
    options.saveChannelIdx double % channel to save
    % Sync related params
    options.syncPulseWindow double = 5000 % # of sync pulse to xcorr
    % Output file name
    options.outputName string % use the same name as session folder if empty
    options.outputPath string % should be a folder, outputs to session folder if empty
end

% sessionpath is typed `string` above; force char so fileparts/[] string
% concatenation downstream behaves like plain text (see the matching fix
% and comment in analyzeSessions.m).
sessionpath = char(sessionpath);

%% Load file and select session
if isfolder(sessionpath)
    session.path = sessionpath;
    [~, sessionName] = fileparts(sessionpath); % last folder name
else
    [session.path, sessionName, ~] = fileparts(sessionpath); % parent folder + filename, extension stripped
end

tokens = strsplit(sessionName, '_');
dateIdx = find(~cellfun('isempty', regexp(tokens, '^\d{6}$', 'once')), 1);
if isempty(dateIdx)
    error('loadSessions: no 6-digit date token found in "%s"', sessionName);
end
animal = strjoin(tokens(1:dateIdx-1), '_');
date = tokens{dateIdx};

disp(strcat('*************',sessionName,'*************'));
session.name = sessionName; % (fix: was "session,name")
session.date = date; session.animal = animal;