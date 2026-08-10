function outputPath = osPathSwitch(input)

arguments
    input % string or char 
end

% Determine root path 
rootPath = '/Users/alexmaropakis/Projects/Project_Dopamine';

% Update rootpath 
dirsplit = split(input,'Project_Dopamine');
outputPath = regexprep([rootPath,dirsplit{2}], '[\\/]', filesep);

end