% Lever Press Analysis Pipeline 
% Alex Maropakis, Northeastern University/Harvard Medical School 

clear; close all; clc; 

% Configure
REC_DIR = '/Users/alexmaropakis/Projects/Project_DoPraxis/Recordings/';
SESSION = REC_DIR + 'dopa_rew_40_2_251209_2mW_500ms_0delay/'; % change with the animal/session
OUTDIR = SESSION + 'plots/';

% Constants
Fs = 1000;
MAX_TRIALS = 400;
MAX_ILI_S = 2;
MIN_BOUT_PRESSES = 3;
% etc

CLR_LEVER = [0.95 0.20 0.60];
CLR_LASER = [0.40 0.75 1.00];
CLR_BASE  = [0.60 0.60 0.60];
CLR_GAP   = [0.18 0.62 0.18];

% Load & Pre-process Data 
s = load(SESSION + '*.mat');
raw = table(s.AI01, s.AI06, s.AI07, s.AI08, 'VariableNames',{'Laser','IR_Sensor','Lever','Sync_Pulse'});
nrm = round(normalize(raw));

[~, peaks] = findpeaks(nrm.Lever);
if numel(peaks) >= MAX_TRIALS + 1
    nrm(peaks(MAX_TRIALS+1)+1:end,:) = [];
end

bin = table(double(nrm.Laser > 0), double(nrm.Lever > 0), 'VariableNames', {'Laser','Lever'});

first = find(diff([0; bin.Lever]) == 1,1);
nrm = nrm(first:end,:);
bin = bin(first:end,:);
N = height(bin);
t = (0:N-1)' / Fs;
bin.Time = t;
nrm.Time = t;

% Extract Events
lever_on_idx  = find(diff([0;bin.Lever]) ==  1);
lever_off_idx = find(diff([bin.Lever; 0      ]) == -1);
lever_on_t    = bin.Time(lever_on_idx);
lever_off_t   = bin.Time(lever_off_idx);
press_dur_s   = (lever_off_t - lever_on_t) + 1/Fs;

laser_on_idx  = find(diff([0;bin.Laser]) ==  1);
laser_off_idx = find(diff([bin.Laser; 0      ]) == -1);
laser_on_t    = bin.Time(laser_on_idx);
laser_off_t   = bin.Time(laser_off_idx);
laser_dur_s   = (laser_off_t - laser_on_t) + 1/Fs;

n_lever = numel(lever_on_t);
n_laser = numel(laser_on_t);

% ILI: lever_off_t(i) → lever_on_t(i+1)
ILI_raw       = lever_on_t(2:end) - lever_off_t(1:end-1);
ILI_mask      = ILI_raw <= MAX_ILI_S;
ILI           = ILI_raw(ILI_mask);
ILI_t_s       = lever_off_t(1:end-1);
ILI_t_s       = ILI_t_s(ILI_mask);
ILI_press_num = find(ILI_mask) + 1;

% IRI
IRI = diff(laser_on_t);

% Inter-bout gaps
gap_mask  = ILI_raw > MAX_ILI_S;
gap_start = lever_off_t(gap_mask);
gap_end   = lever_on_t(find(gap_mask) + 1);
gap_dur   = gap_end - gap_start;
t_end     = t(end);

% Save as a .mat file for downstream analysis