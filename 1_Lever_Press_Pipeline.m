% Lever Press Analysis Pipeline 
% Alex Maropakis, Northeastern University/Harvard Medical School 

clear; close all; clc; 

% Configure
REC_DIR = '/Users/alexmaropakis/Projects/Project_DoPraxis/Recordings/';
SESSION = REC_DIR + 'dopa_rew_40_2_251209_2mW_500ms_0delay'; % change with the animal/session
OUTDIR = SESSION + '/plots/';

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
s = load(SESSION + *.mat);
raw = table(s.AI01, s.AI06, s.AI07, s.AI08, 'VariableNames',{'Laser','IR_Sensor','Lever','Sync_Pulse'});
nrm = rund(normalize(raw));

[~, peaks] = findpeaks(nrm.Lever);
if numel(peaks) >= MAX_TRIALS + 1
    nrm(peaks(MAX_TRIALS+1)+1:end,:) = [];
end

bin = table(double(nrm.Laser > 0), double(nrm.Lever > 0), 'VariableNames', {'Laser','Lever'});

first = find(dff([0; bin.Lever]) == 1,1);
nrm = nrm(first:end,:);
bin = bin(first:end,:);
N = height(bin);
t = (0:N-1)' / Fs;
bin.Time = t;
nrm.Time = t;

