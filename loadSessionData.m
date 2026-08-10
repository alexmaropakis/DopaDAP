% loadSessionData
% Alex Maropakis, 08/07/2026

clear; close all; loadDopaDAP;

% Select sessions via uipickfiles
% Make sure to have run organizeRecordingFiles.m first to sort each .mat
% file into its own session folder per animal
sessionList = uipickfiles('FilterSpec',osPathSwitch('/Users/alexmaropakis/Projects/Project_Dopamine/Recordings'));

[analysisParams, canceled] = inputAnalysisParams(sessionList, plotBehavior=false)

if canceled; return; end

% Select session params
[sessionParams,canceled] = inputSessionParams(sessionList, ...
                                paradigm=1, ...
                                redLED=false, ...
                                blueLED=true, ...
                                redLaser=false, ...
                                blueLaser=false, ...
                                redLEDPower=1, blueLEDPower=1, ...
                                redLaserPower=2, blueLaserPower=2, ...
                                redLEDPulseDuration=500, blueLEDPulseDuration=500, ...
                                redLaserPulseDuration=500, blueLaserPulseDuration=500)
if canceled; return; end

taskList = cell(size(sessionList));
taskOptions = {'lever', 'licking'}; % 1 = lever, 2 = licking
redLEDFlagList = cell(size(sessionList));
blueLEDFlagList = cell(size(sessionList));
redLaserFlagList = cell(size(sessionList));
blueLaserFlagList = cell(size(sessionList));
redLEDPatternList = cell(size(sessionList));
blueLEDPatternList = cell(size(sessionList));
redLaserPatternList = cell(size(sessionList));
blueLaserPatternList = cell(size(sessionList));

for s = 1:length(sessionList)
    taskList{s} = taskOptions{sessionParams(s).Paradigm};
    % Baseline/no-opto sessions ignore whatever the checkboxes say and run
    % with every opto channel off, so only the paradigm's behavior
    % channels get extracted.
    redLEDFlagList{s} = sessionParams(s).redLED && ~sessionParams(s).baseline;
    blueLEDFlagList{s} = sessionParams(s).blueLED && ~sessionParams(s).baseline;
    redLaserFlagList{s} = sessionParams(s).redLaser && ~sessionParams(s).baseline;
    blueLaserFlagList{s} = sessionParams(s).blueLaser && ~sessionParams(s).baseline;
    redLEDPatternList{s} = {sessionParams(s).redLEDPower,sessionParams(s).redLEDPulseDuration};
    blueLEDPatternList{s} = {sessionParams(s).blueLEDPower,sessionParams(s).blueLEDPulseDuration};
    redLaserPatternList{s} = {sessionParams(s).redLaserPower,sessionParams(s).redLaserPulseDuration};
    blueLaserPatternList{s} = {sessionParams(s).blueLaserPower,sessionParams(s).blueLaserPulseDuration};
end

% Run each session
for s = 1:length(sessionList)
    close all;
    clearvars -except s sessionList errorSessionIdx analysisParams sessionParams taskList reloadAll ...
        redLEDFlagList blueLEDFlagList redLaserFlagList blueLaserFlagList ...
        redLEDPatternList blueLEDPatternList redLaserPatternList blueLaserPatternList
    idx = s; % loop through all
    dirsplit = strsplit(sessionList{idx},filesep);
    sessionName = dirsplit{end}; clear dirsplit
try
        loadSessions(sessionList{idx});
        analyzeSessions(sessionList{idx}, ...
            task=taskList{idx}, ...
            redLED=redLEDFlagList{idx}, ...
            blueLED=blueLEDFlagList{idx}, ...
            redLaser=redLaserFlagList{idx}, ...
            blueLaser=blueLaserFlagList{idx}, ...
            redLEDPattern=redLEDPatternList{idx}, ...
            blueLEDPattern=blueLEDPatternList{idx}, ...
            redLaserPattern=redLaserPatternList{idx}, ...
            blueLaserPattern=blueLaserPatternList{idx}, ...
            plotBehavior=analysisParams(idx).plotBehavior);
catch ME
        disp(getReport(ME));
        warning(['Session ', sessionName, ' has an error, skipped!!!']);
continue
end
end
close all;
return