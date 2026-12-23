function dopaDAPDir = loadDopaDAP()
% loadDopaDAP  Put DopaDAP's Methods folder (and its subfolders) on the path.
%
% This file lives at the repository root, so the root is simply the folder it
% sits in -- no searching required, and it works the same whether it is called
% from a script, a function, or the command line.
%
% Adapted from Shun Li's NeuroDAP loader, Harvard Medical School.

dopaDAPDir = fileparts(mfilename('fullpath'));
methodsDir = fullfile(dopaDAPDir, 'Methods');

if ~isfolder(methodsDir)
    error('loadDopaDAP: no Methods folder found in %s', dopaDAPDir);
end

addpath(genpath(methodsDir));
fprintf('DopaDAP loaded from %s\n', dopaDAPDir);

end
