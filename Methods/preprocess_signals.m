function [raw, bin, t, Fs] = preprocess_signals(data)
% PREPROCESS_SIGNALS
% Binarize and trim raw lever-press ICSS recordings.
%
% INPUT
%   data : path to .mat file
%
% OUTPUTS
%   raw : trimmed raw analog channels
%   bin : trimmed binarized channels
%   t   : time vector (s)
%   Fs  : sampling frequency

    s = load(data);

    max_trials = 400;
    Fs = 1000;

    raw = table( ...
        s.AI01, ...
        s.AI02, ...
        s.AI06, ...
        s.AI07, ...
        s.AI08, ...
        'VariableNames', ...
        {'Laser','LED','IR_Sensor','Lever','Sync_Pulse'});

    %% Laser Schmitt trigger

    voltage_signal_laser = raw.Laser;

    binary_signal_laser = false(size(voltage_signal_laser));
    current_state_laser = false;

    high_threshold_laser = -2;
    low_threshold_laser  = -800;

    for i = 1:numel(voltage_signal_laser)

        if voltage_signal_laser(i) >= high_threshold_laser
            current_state_laser = true;

        elseif voltage_signal_laser(i) <= low_threshold_laser
            current_state_laser = false;
        end

        binary_signal_laser(i) = current_state_laser;
    end

    %% Lever Schmitt trigger

    voltage_signal_lever = raw.Lever;

    binary_signal_lever = false(size(voltage_signal_lever));
    current_state_lever = false;

    high_threshold_lever = 3000;
    low_threshold_lever  = 300;

    for i = 1:numel(voltage_signal_lever)

        if voltage_signal_lever(i) >= high_threshold_lever
            current_state_lever = true;

        elseif voltage_signal_lever(i) <= low_threshold_lever
            current_state_lever = false;
        end

        binary_signal_lever(i) = current_state_lever;
    end

    %% Binarized table

    bin = table( ...
        binary_signal_laser, ...
        binary_signal_lever, ...
        'VariableNames', {'Laser','Lever'});

    %% Trial cap by lever rising edges

    lever_on_idx = find(diff([false; bin.Lever]) == 1);

    assert(~isempty(lever_on_idx), ...
        'No lever presses detected... something wrong!');

    if numel(lever_on_idx) > max_trials

        cutoff = lever_on_idx(max_trials + 1) - 1;

        raw = raw(1:cutoff,:);
        bin = bin(1:cutoff,:);
    end

    %% Trim to first lever press

    first_press = find(diff([false; bin.Lever]) == 1, 1, 'first');

    raw = raw(first_press:end,:);
    bin = bin(first_press:end,:);

    %% Time vector

    t = (0:height(bin)-1)' ./ Fs;
    bin.Time = t;

    %% Save processed file

    [folder, name] = fileparts(data);
    outfile = fullfile(folder, name + "_processed.mat");

    save(outfile, "raw", "bin", "Fs", "t");

    fprintf("Saved %s (%d samples)\n", outfile, height(bin));

end