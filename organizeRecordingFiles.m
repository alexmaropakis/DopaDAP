% organizeRecordingFiles  Give every recording its own folder.
% Alex Maropakis
%
% The rest of the pipeline expects one session per folder, named after the
% recording inside it. This moves any loose .mat sitting at the top level of
% the folders you select into a subfolder of its own name; recordings that
% already have one are left alone. Nothing moves until you confirm the list.

clear; close all; loadDopaDAP;

recordingsDir = osPathSwitch('/Users/alexmaropakis/Projects/Project_Dopamine/Recordings');

%% Select the folders to organize
picked = uipickfiles('FilterSpec', recordingsDir, 'Prompt', 'Select folders to organize');
if ~iscell(picked) || isempty(picked)
    disp('organizeRecordingFiles: nothing selected.'); return
end

folders = picked(cellfun(@isfolder, picked));
if numel(folders) < numel(picked)
    warning('Ignoring %d selected item(s) that are not folders.', numel(picked) - numel(folders));
end
if isempty(folders)
    disp('organizeRecordingFiles: no folders selected.'); return
end

%% Plan the moves
sources      = {};
destinations = {};
nAlreadyDone = 0;

for f = 1:numel(folders)
    recordings = dir(fullfile(folders{f}, '*.mat'));
    for m = 1:numel(recordings)
        [~, baseName] = fileparts(recordings(m).name);
        destination = fullfile(folders{f}, baseName);
        if isfolder(destination)
            nAlreadyDone = nAlreadyDone + 1;
            continue
        end
        sources{end+1}      = fullfile(recordings(m).folder, recordings(m).name); %#ok<SAGROW>
        destinations{end+1} = destination; %#ok<SAGROW>
    end
end

if isempty(sources)
    fprintf('Nothing to do -- all %d recording(s) already have their own folder.\n', nAlreadyDone);
    return
end

%% Confirm, then move
disp('*********** planned moves ***********');
for i = 1:numel(sources)
    fprintf('%s\n  -> %s\n', sources{i}, destinations{i});
end
fprintf('\n%d file(s) to move, %d already organized.\n', numel(sources), nAlreadyDone);

if ~strncmpi(input('Proceed? (y/n): ', 's'), 'y', 1)
    disp('organizeRecordingFiles: aborted, nothing moved.'); return
end

for i = 1:numel(sources)
    mkdir(destinations{i});
    movefile(sources{i}, destinations{i});
    fprintf('Moved: %s\n', sources{i});
end

fprintf('\nDone! Moved %d file(s).\n', numel(sources));
