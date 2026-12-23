function outputPath = osPathSwitch(inputPath)
% osPathSwitch  Re-root a project path onto this machine and normalize its
% separators, so the same script runs unchanged across computers.
%
% Anything up to and including the project anchor folder is replaced with this
% machine's project root; paths that do not contain the anchor are passed
% through with their separators fixed. Point rootPath at the project folder
% when moving to a new computer.

arguments
    inputPath (1,:) char
end

anchor   = 'Project_Dopamine';
rootPath = '/Users/alexmaropakis/Projects/Project_Dopamine';

parts = strsplit(inputPath, anchor);
if numel(parts) > 1
    outputPath = [rootPath, parts{end}];
else
    outputPath = inputPath;
end

outputPath = strrep(strrep(outputPath, '\', filesep), '/', filesep);

end
