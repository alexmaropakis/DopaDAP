%{

Lever Pressing ICSS Task 
Data Analysis Pipeline -- batch driver

Alex Maropakis
Northeastern University
Harvard Medical School, Sabatini Lab 

%}

clear; close all; clc 
addpath('./methods'); % required for processing methods 
addpath('./plotting'); % required for plotting methods 

%% Configuration
recordings_dir = "/Users/alexmaropakis/Projects/Project_DoPraxis/Recordings/"; % separate project dir with data
session_dir    = recordings_dir + "dopa_rew_40_2/"; % replace with name of animal & sessions being analyzed

data = dir(fullfile(session_dir, "**", "*.mat"));
data = data(~endsWith({data.name}, "_processed.mat"));
assert(~isempty(data), "Sorry!!! No .mat file found under %s", fullfile(recordings_dir, session_dir));

CLR_LEVER = [0.95 0.20 0.60];
CLR_LASER = [0.40 0.75 1.00];
CLR_BASE  = [0.60 0.60 0.60];
CLR_GAP   = [0.18 0.62 0.18];

%% Load / preprocess and extract events, one entry per session
sessions = struct([]);
for k = 1:numel(data)
    source = fullfile(data(k).folder, data(k).name);
    [folder, name] = fileparts(source);
    processed = fullfile(folder, name + "_processed.mat");
    try
        if isfile(processed)
            S = load(processed);
            raw = S.raw;  bin = S.bin;  t = S.t;  Fs = S.Fs;
            fprintf("Loaded %s\n", processed);
            % [raw, bin, t, Fs] = preprocess_signals(source);
        else
            [raw, bin, t, Fs] = preprocess_signals(source);
        end
        
        % extract all events/metrics for this session
        ev = extract_events(bin, Fs);

        sessions(end+1).name = name;
        sessions(end).bin    = bin;
        sessions(end).t      = t;
        sessions(end).Fs     = Fs;
        sessions(end).raw    = raw;
        sessions(end).ev = ev;
        sessions(end).n_laser = ev.n_laser;
        sessions(end).n_lever = ev.n_lever;
        sessions(end).lever_on_t  = ev.lever_on_t;
        sessions(end).lever_off_t = ev.lever_off_t;
        sessions(end).laser_on_t  = ev.laser_on_t;
        sessions(end).laser_off_t = ev.laser_off_t;
        sessions(end).ILI      = ev.ILI;
        sessions(end).ILI_raw  = ev.ILI_raw;
        sessions(end).ILI_mask = ev.ILI_mask;
        sessions(end).IRI = ev.IRI;
        sessions(end).ILI_pre  = ev.ILI_pre;
        sessions(end).ILI_post = ev.ILI_post;
        sessions(end).rate_time = ev.rate_time;
        sessions(end).rate_val  = ev.rate_val;
        sessions(end).laser_press_flag = ev.laser_press_flag;
        sessions(end).laser_idx        = ev.laser_idx;

        fprintf("  %s: %d presses, %d laser events \n", name, ev.n_lever, ev.n_laser);

    catch err
        fprintf(2, "ERROR!!! SKIPPED %s: %s\n", data(k).name, err.message);
    end
end
fprintf("\nLoaded %d sessions.\n", numel(sessions));

%% Plotting 

% Peak Detection QC
