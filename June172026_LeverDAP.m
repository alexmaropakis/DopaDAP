%{

Lever Pressing ICSS Task 
Data Analysis Pipeline -- batch driver

Alex Maropakis
Northeastern University
Harvard Medical School, Sabatini Lab 

%}

clear; close all; clc 
addpath('./Methods'); % required to use methods .m files 

%% Configuration
recordings_dir = "/Users/alexmaropakis/Projects/Project_DoPraxis/Recordings/";
session_dir    = recordings_dir + "dopa_rew_40_2/"; % replace with name of animal & sessions being analyzed
MAX_ILI_S      = 2;                 % max inter-lever interval (s); longer = inter-bout

data = dir(fullfile(session_dir, "**", "*.mat"));
data = data(~endsWith({data.name}, "_processed.mat"));
assert(~isempty(data), "Sorry!!! No .mat file found under %s", fullfile(recordings_dir, session_dir));

%% Load / preprocess and extract events, one entry per session
sessions = struct([]);
for k = 1:numel(data)
    source = fullfile(data(k).folder, data(k).name);
    [folder, name] = fileparts(source);
    processed = fullfile(folder, name + "_processed.mat");
    try
        if isfile(processed)
            % S = load(processed);
            % raw = S.raw;  bin = S.bin;  t = S.t;  Fs = S.Fs;
            % fprintf("Loaded %s\n", processed);
            [raw, bin, t, Fs] = preprocess_signals(source);
        else
            [raw, bin, t, Fs] = preprocess_signals(source);
        end
        
        % extract all events/metrics for this session
        ev = extract_events(bin, Fs, max_ili_s=MAX_ILI_S);

        % stash signals + events together
        sessions(end+1).name = name;   
        sessions(end).bin    = bin;
        sessions(end).t      = t;
        sessions(end).Fs     = Fs;
        sessions(end).ev     = ev;
        sessions(end).raw  = raw;   

        fprintf("  %s: %d presses, %d laser events (mean IRI = %.1f s)\n", ...
            name, ev.n_lever, ev.n_laser, mean(ev.IRI));

    catch err
        fprintf(2, "ERROR!!! SKIPPED %s: %s\n", data(k).name, err.message);
    end
end

fprintf("\nLoaded %d sessions.\n", numel(sessions));