function folders = findSessionFolders(picked)
% findSessionFolders  Turn whatever was picked into a list of session folders.
%
% Pick an animal's folder and every session inside it comes along; pick the
% Recordings folder and every session of every animal does. Picking the session
% folders themselves still works, as does picking a recording .mat directly --
% all three are the same question, so the picker does not need to care which
% level you happened to click on.
%
% A folder counts as a session if it holds a recording .mat. Files this pipeline
% wrote (<session>_processed.mat) do not count, or a folder would look like a
% session on the strength of its own output.
%
% INPUT
%   picked - cell array of paths, as returned by uipickfiles
%
% OUTPUT
%   folders - cell array of session folders, sorted (which orders them by
%             animal and then by date, given the naming convention)

arguments
    picked cell
end

folders = {};
for i = 1:numel(picked)
    path = picked{i};

    if isfile(path)
        recordings = dir(path);
    elseif isfolder(path)
        recordings = dir(fullfile(path, '**', '*.mat'));
    else
        warning('findSessionFolders: %s does not exist -- skipped.', path);
        continue
    end

    recordings = recordings(~endsWith({recordings.name}, '_processed.mat'));
    folders = [folders, {recordings.folder}]; %#ok<AGROW>
end

folders = unique(folders);

end
