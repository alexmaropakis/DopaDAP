function [raw, bin, t, Fs] = preprocess_signals(data)
%   Binarize and trim raw lever-press ICSS recordings. 
%   [raw, bin, t, Fs] = PREPROCESS_SIGNALS(source) loads the .mat file at
%   SOURCE, binarizes each analog channel with a hysteresis (Schmitt)
%   threshold, caps the session at a maximum number of lever presses, trims
%   to the first press, and returns the processed data.
%
%   Outputs:
%     raw  table of trimmed raw analog channels
%     bin  table of binarized channels (+ Time column)
%     t    time vector (s), t=0 at first press
%     Fs   sampling frequency used
%
%   Example:
%     [raw, bin, t, Fs] = preprocess_signals("session01.mat");

%   voltage data oscillates between -0.9/1 to -830 for laser and 160 to 3658 for lever, sync pulse is about 20-736 
%   How to set a good threshold for this? Apply TWO SEPARATE THRESHOLDS!

    s = load(data);
    max_trials = 400; 
    Fs = 1000; % sampling frequency 
    raw = table(s.AI01, s.AI02, s.AI06, s.AI07, s.AI08, 'VariableNames', {'Laser','LED','IR_Sensor','Lever','Sync_Pulse'});

    % Implement a Schmitt trigger-style approach with dual thresholds (upper, lower)
    % Laser thresholding 
    voltage_signal_laser = raw.Laser;
    binary_signal_laser = false(size(voltage_signal_laser));
    current_state_laser = false; % assume starting at LOW

    high_threshold_laser = -200;
    low_threshold_laser = -800;

    for i = 1:length(binary_signal_laser)
        if voltage_signal_laser(i) >= high_threshold_laser
            current_state_laser = true;
        elseif voltage_signal_laser(i) <= low_threshold_laser
            current_state_laser = false;
        end
        binary_signal_laser(i) = current_state_laser;
    end

    % Lever thresholding 
    voltage_signal_lever = raw.Lever;
    binary_signal_lever = false(size(voltage_signal_lever)); 
    current_state_lever = false;
    
    high_threshold_lever = 3000;
    low_threshold_lever = 300;

    for i = 1:length(binary_signal_lever)
        if voltage_signal_lever(i) >= high_threshold_lever
            current_state_lever = true;
        elseif voltage_signal_lever(i) <= low_threshold_lever
            current_state_lever = false;
        end
        binary_signal_lever(i) = current_state_lever;
    end

    %%% AS WE GET THE VALUES FOR LED, IR, SYNC IMPLEMENT ACCORDINGLY!!!

    % Save as bin 
    bin = table(double(binary_signal_laser), double(binary_signal_lever), 'VariableNames', {'Laser','Lever'});

    % Trial cap by rising edge 
    lever_on_idx = find(diff([0; bin.Lever]) == 1);  % one index per press onset
    assert(~isempty(lever_on_idx), 'No lever presses detected... something wrong!');
    if numel(lever_on_idx) > max_trials
        cutoff = lever_on_idx(max_trials + 1) - 1;  % last sample of last kept trial
        raw = raw(1:cutoff, :);
        bin = bin(1:cutoff, :);
    end

    % Trim to first lever press
    first_press = find(diff([0; bin.Lever]) == 1, 1);
    raw = raw(first_press:end, :);
    bin = bin(first_press:end, :);
    t = (0:height(bin)-1)' / Fs;
    bin.Time = t;

    % Save as a processed .mat file for downstream analysis
    [folder, name] = fileparts(data);
    outfile = fullfile(folder, name + "_processed.mat");

    save(outfile, "raw", "bin", "Fs", "t");
    fprintf("Saved %s (%d samples)\n", outfile, height(bin));

end