function [raw, bin, t, Fs] = preprocess_signals(data)
%   Binarize and trim raw lever-press ICSS recordings. 
%   [raw, bin, t, Fs] = PREPROCESS_SIGNALS(source) loads the .mat file at
%   SOURCE, binarizes each analog channel with a hysteresis (Schmitt)
%   threshold, caps the session at a maximum number of lever presses, trims
%   to first/last press with 10s padding, and returns processed data.
%
%   Outputs:
%     raw  table of trimmed raw analog channels
%     bin  table of binarized channels (+ Time column)
%     t    time vector (s), t=0 at trimmed start
%     Fs   sampling frequency used

    s = load(data);
    max_trials = 400; 
    Fs = 1000; % sampling frequency 

    raw = table(s.AI01, s.AI02, s.AI06, s.AI07, s.AI08, ...
        'VariableNames', {'Laser','LED','IR_Sensor','Lever','Sync_Pulse'});

    % Laser Schmitt trigger
    voltage_signal_laser = raw.Laser;
    binary_signal_laser = false(size(voltage_signal_laser));
    current_state_laser = false;

    high_threshold_laser = -200;
    low_threshold_laser  = -800;

    for i = 1:length(binary_signal_laser)
        if voltage_signal_laser(i) >= high_threshold_laser
            current_state_laser = true;
        elseif voltage_signal_laser(i) <= low_threshold_laser
            current_state_laser = false;
        end
        binary_signal_laser(i) = current_state_laser;
    end

    % Lever Schmitt trigger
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

    bin = table(double(binary_signal_laser), double(binary_signal_lever), ...
        'VariableNames', {'Laser','Lever'});

    % detect lever events
    lever_on_idx = find(diff([0; bin.Lever]) == 1);
    lever_off_idx = find(diff([bin.Lever; 0]) == -1);

    assert(~isempty(lever_on_idx), 'No lever presses detected... something wrong!');

    % align safety
    if lever_off_idx(1) < lever_on_idx(1)
        lever_off_idx(1) = [];
    end
    if numel(lever_off_idx) < numel(lever_on_idx)
        lever_off_idx(end+1) = length(bin.Lever);
    end

    % cap trials
    if numel(lever_on_idx) > max_trials
        cutoff = lever_on_idx(max_trials + 1) - 1;
        raw = raw(1:cutoff, :);
        bin = bin(1:cutoff, :);

        lever_on_idx = find(diff([0; bin.Lever]) == 1);
        lever_off_idx = find(diff([bin.Lever; 0]) == -1);

        if lever_off_idx(1) < lever_on_idx(1)
            lever_off_idx(1) = [];
        end
        if numel(lever_off_idx) < numel(lever_on_idx)
            lever_off_idx(end+1) = length(bin.Lever);
        end
    end

    % first + last press
    first_press = lever_on_idx(1);
    last_press  = lever_on_idx(400);

    pad = round(10 * Fs);

    start_idx = max(1, first_press - pad);
    end_idx   = min(height(bin), last_press + pad);

    raw = raw(start_idx:end_idx, :);
    bin = bin(start_idx:end_idx, :);

    t = (0:height(bin)-1)' / Fs;
    bin.Time = t;

    [folder, name] = fileparts(data);
    outfile = fullfile(folder, name + "_processed.mat");

    save(outfile, "raw", "bin", "Fs", "t");
    fprintf("Saved %s (%d samples)\n", outfile, height(bin));

end