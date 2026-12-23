% loadSessionData  DopaDAP entry point.
% Alex Maropakis
%
% 1. Pick what to run: a session folder, an animal's folder (every session in
%    it comes along), or the Recordings folder itself. Run
%    organizeRecordingFiles.m first if the recordings are still loose files.
% 2. In one dialog, set each session's paradigm and stim type, tick reprocess
%    and pick the analyses to run. Everything else -- animal, date, power,
%    pulse duration, delay -- is read off the filename.
% 3. Each session is processed into <session>_processed.mat: its events, a
%    gap-filled timeline, and its parameters. A session that already has that
%    file is reused as-is unless reprocess was ticked for it.
% 4. The selected analyses run on the result.

clear; close all; loadDopaDAP;

recordingsDir = osPathSwitch('/Users/alexmaropakis/Projects/Project_Dopamine/Recordings');

% A control animal, if named, is left out of the cohort figures and compared
% in its own (Experiment_VsControl). Empty: every animal is treated alike.
controlAnimal = '';

%% Select sessions -- a session folder, an animal's folder, or Recordings
picked = uipickfiles('FilterSpec', recordingsDir, ...
    'Prompt', 'Select sessions, or an animal folder to take all of its sessions');
if ~iscell(picked) || isempty(picked)
    disp('loadSessionData: nothing selected.'); return
end

sessionList = findSessionFolders(picked);
if isempty(sessionList)
    warning('loadSessionData: no recordings found in the selection.'); return
end
fprintf('Found %d session(s) in %d selected item(s).\n', numel(sessionList), numel(picked));

%% Set up every session and pick the analyses, in one dialog
[selection, analyses, canceled] = inputSessionParams(sessionList);
if canceled
    disp('loadSessionData: canceled.'); return
end

%% Process every session
sessions = struct([]);
for s = 1:numel(sessionList)
    try
        session = loadSession(sessionList{s}, selection(s));
        if isempty(sessions)
            sessions = session;
        else
            sessions(end+1) = session; %#ok<SAGROW>
        end
    catch ME
        warning('Session %s failed -- skipped.', sessionList{s});
        disp(getReport(ME));
    end
end

if isempty(sessions)
    warning('loadSessionData: no session could be processed.'); return
end

%% Run the selected analyses
if ismember('plotSession', analyses)
    for s = 1:numel(sessions)
        plotSession(sessions(s));
        close all;
    end
end

if ismember('plotAnimal', analyses)
    % Grouped case-insensitively -- the same animal is not always typed the
    % same way from one filename to the next.
    [~, ~, animalIdx] = unique(lower({sessions.animal}));
    for a = 1:max(animalIdx)
        plotAnimal(sessions(animalIdx == a));
    end
end

if ismember('plotExperiment', analyses)
    plotExperiment(sessions, controlAnimal=controlAnimal);
end

fprintf('\nDone: %d of %d session(s) processed.\n', numel(sessions), numel(sessionList));
