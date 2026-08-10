function dopaDAPDir = loadDopaDAP()
% loadDopaDAP  Add DopaDAP methods folder to MATLAB path 

% dopaDAPDir = loadDopaDAP()

% This function automatically finds the main DopaDAP folder by starting
% from the folder of the script/function that called loadDopaDAP, then
% walking upward until it finds a folder that contains "Methods". The
% script calling loadDopaDAP must be located inside the DopaDAP folder or
% one of its subfolders. 

% This code is adapted from Shun Li, Harvard Medical School

% Find candidate folders for the DopaDAP root 
stack = dbstack('-completenames');

candidateStartDirs = {};

if numel(stack) >= 2
    % Called from script or function
    callerPath = stack(2).file;
    candidateStartDirs{end+1} = fileparts(callerPath);
end

% If running from temporary Editor_* scripts, caller is outside repository,
% so fall back to the folder containing this loader and then the Current
% Folder
candidateStartDirs{end+1} = fileparts(mfilename('fullpath'));
candidateStartDirs{end+1} = pwd;
candidateStartDirs = unique(candidateStartDirs, 'stable');

% Walk upward from each candidate until we find the DopaDAP folder
dopaDAPDir = '';

for i = 1:numel(candidateStartDirs)
    startDir = candidateStartDirs{i};
    searchDir = startDir;

    while ~isfolder(fullfile(searchDir, 'Methods'))
        parentDir = fileparts(searchDir);

        % If parentDir = searchDir, we reached filesystem root and did not
        % find a Methods folder
        if strcmp(parentDir, searchDir)
            searchDir = '';
            break
        end

        searchDir = parentDir; 
    end

    if ~isempty(searchDir)
        dopaDAPDir = searchDir;
        break
    end
end

if isempty(dopaDAPDir)
    error(['Could not find the DopaDAP root folder. ', ...
        'Starting folders were: %s'], strjoin(candidateStartDirs, ', '));
end

% DopaDAP/Methods to MATLAB path
methodsDir = fullfile(dopaDAPDir, 'Methods');

if ~isfolder(methodsDir)
    error('Found DopaDAP root, but Methods folder does not exist: %s', methodsDir);
end

addpath(genpath(methodsDir));

fprintf('DopaDAP loaded from: %s\n', dopaDAPDir);
fprintf('Added Methods folder to path: %s\n', methodsDir);

end