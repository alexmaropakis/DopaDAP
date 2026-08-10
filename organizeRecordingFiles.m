% organizeRecordingFiles
% Alex Maropakis, 08/10/2026
% Purpose: For each folder you select under Recordings, move any loose
%          top-level .mat file into its own same-named subfolder (mirroring
%          the per-session layout already used under figures/<sessionName>/).
%          .mat files that already have a matching subfolder are left alone.

clear; close all; loadDopaDAP;

%% Select folders to organize
picked = uipickfiles('FilterSpec', osPathSwitch('/Users/alexmaropakis/Projects/Project_Dopamine/Recordings'));
if isequal(picked, 0) || isempty(picked)
    disp('organizeRecordingFiles: nothing selected, exiting.');
    return
end

isPickedFolder = cellfun(@isfolder, picked);
if any(~isPickedFolder)
    warning('organizeRecordingFiles: ignoring %d selected item(s) that are not folders.', sum(~isPickedFolder));
end
folders = picked(isPickedFolder);
if isempty(folders)
    disp('organizeRecordingFiles: no folders selected, exiting.');
    return
end

%% Build the list of planned moves
sources = {};
destinations = {};
alreadyOrganizedCount = 0;

for f = 1:length(folders)
    folder = folders{f};
    matFiles = dir(fullfile(folder, '*.mat'));
    for m = 1:length(matFiles)
        source = fullfile(matFiles(m).folder, matFiles(m).name);
        [~, baseName] = fileparts(matFiles(m).name);
        destFolder = fullfile(folder, baseName);
        if isfolder(destFolder)
            alreadyOrganizedCount = alreadyOrganizedCount + 1;
            continue
        end
        sources{end+1} = source; %#ok<AGROW>
        destinations{end+1} = destFolder; %#ok<AGROW>
    end
end

%% Preview
disp('*********** organizeRecordingFiles: planned moves ***********');
if isempty(sources)
    disp('Nothing to do -- every .mat file already has its own folder.');
    fprintf('(%d file(s) already organized)\n', alreadyOrganizedCount);
    return
end

for i = 1:length(sources)
    fprintf('%s\n  -> %s\n', sources{i}, destinations{i});
end
fprintf('\n%d file(s) will be moved into their own folder (%d already organized, skipped).\n', ...
    length(sources), alreadyOrganizedCount);

%% Confirm
answer = input('Proceed with these moves? (y/n): ', 's');
if isempty(answer) || ~strcmpi(answer(1), 'y')
    disp('organizeRecordingFiles: aborted, no changes made.');
    return
end

%% Execute
movedCount = 0;
for i = 1:length(sources)
    mkdir(destinations{i});
    movefile(sources{i}, destinations{i});
    fprintf('Moved: %s -> %s\n', sources{i}, destinations{i});
    movedCount = movedCount + 1;
end

fprintf('\nDone! Moved %d file(s), %d already organized, skipped.\n', movedCount, alreadyOrganizedCount);
