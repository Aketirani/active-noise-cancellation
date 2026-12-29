function settings = loadparameterconfig()
% Read the shared parameter file relative to the repository.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
settings = loadconfig(fullfile(root, 'config', 'parameters.txt'));
end
