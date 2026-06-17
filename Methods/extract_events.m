function ev = extract_events(bin, Fs, opts)
% EXTRACT_EVENTS
% Derive lever/laser events and behavioral metrics from one session.
%
% INPUTS
%   bin : table with columns Lever, Laser, Time
%   Fs  : sampling frequency (Hz)
%
% OPTIONS
%   max_ili_s    : max within-bout inter-lever interval (s) [default 2]
%   refractory_s : post-reward dead time (s)               [default 0.75]
%   reward_win_s : max press->laser latency (s)            [default 0.6]
%
% OUTPUT
%   ev : struct containing event times, counts, intervals,
%        reward classifications, and pre/post reward metrics

    arguments
        bin table
        Fs  (1,1) double
        opts.max_ili_s    (1,1) double = 2
        opts.refractory_s (1,1) double = 0.75
        opts.reward_win_s (1,1) double = 0.6
    end

    MAX_ILI_S = opts.max_ili_s;

    %% Lever events

    lever_on_idx  = find(diff([false; bin.Lever]) == 1);
    lever_off_idx = find(diff([bin.Lever; false]) == -1);

    ev.lever_on_t  = bin.Time(lever_on_idx);
    ev.lever_off_t = bin.Time(lever_off_idx);
    ev.press_dur_s = (ev.lever_off_t - ev.lever_on_t) + 1/Fs;

    %% Laser events

    laser_on_idx  = find(diff([false; bin.Laser]) == 1);
    laser_off_idx = find(diff([bin.Laser; false]) == -1);

    ev.laser_on_t  = bin.Time(laser_on_idx);
    ev.laser_off_t = bin.Time(laser_off_idx);
    ev.laser_dur_s = (ev.laser_off_t - ev.laser_on_t) + 1/Fs;

    %% Counts

    ev.n_lever = numel(ev.lever_on_t);
    ev.n_laser = numel(ev.laser_on_t);

    %% Classify presses: rewarded / refractory / unrewarded

    REWARD_LEAD = 0.05;  % laser may slightly precede recorded press onset

    rewarded = false(ev.n_lever, 1);

    for j = 1:ev.n_laser

        lt = ev.laser_on_t(j);

        % Most recent press that could have triggered this laser
        cand = find(ev.lever_on_t <= lt + REWARD_LEAD, 1, 'last');

        if ~isempty(cand)

            press_to_laser_latency = lt - ev.lever_on_t(cand);

            if press_to_laser_latency <= opts.reward_win_s
                rewarded(cand) = true;
            end

        end

    end

    refractory = false(ev.n_lever, 1);

    for i = 1:ev.n_lever

        if rewarded(i)
            continue
        end

        pt = ev.lever_on_t(i);

        prior_lasers = ev.laser_on_t(ev.laser_on_t < pt);

        if ~isempty(prior_lasers)
            refractory(i) = (pt - prior_lasers(end)) <= opts.refractory_s;
        end

    end

    unrewarded = ~rewarded & ~refractory;

    press_class = strings(ev.n_lever,1);
    press_class(rewarded)   = "rewarded";
    press_class(refractory) = "refractory";
    press_class(unrewarded) = "unrewarded";

    ev.press_class = categorical( ...
        press_class, ...
        ["rewarded","refractory","unrewarded"]);

    ev.n_rewarded   = sum(rewarded);
    ev.n_refractory = sum(refractory);
    ev.n_unrewarded = sum(unrewarded);

    %% Inter-lever intervals (within-bout)

    if ev.n_lever >= 2

        ILI_raw = ev.lever_on_t(2:end) - ev.lever_off_t(1:end-1);

        ev.ILI_mask = ILI_raw <= MAX_ILI_S;
        ev.ILI      = ILI_raw(ev.ILI_mask);

    else

        ev.ILI_mask = false(0,1);
        ev.ILI      = [];

    end

    %% Inter-reward intervals

    if ev.n_laser >= 2
        ev.IRI = diff(ev.laser_on_t);
    else
        ev.IRI = [];
    end

    %% Laser-aligned presses

    % Use the rewarded presses identified above.
    laser_press_flag = rewarded;

    laser_idx = find(laser_press_flag);

    % Need two prior presses and one following press
    laser_idx = laser_idx( ...
        laser_idx > 2 & ...
        laser_idx < ev.n_lever);

    %% Pre/post reward latency analysis

    pre_mask = ...
        ~laser_press_flag(laser_idx - 1) & ...
        ~laser_press_flag(laser_idx - 2);

    laser_idx = laser_idx(pre_mask);

    ev.laser_idx = laser_idx;

    if isempty(laser_idx)

        ev.ILI_pre    = [];
        ev.ILI_post   = [];
        ev.t_pre_min  = [];
        ev.t_post_min = [];

    else

        ev.ILI_pre = ...
            ev.lever_on_t(laser_idx) - ...
            ev.lever_on_t(laser_idx - 1);

        ev.ILI_post = ...
            ev.lever_on_t(laser_idx + 1) - ...
            ev.lever_on_t(laser_idx);

        ev.t_pre_min = ...
            ev.lever_on_t(laser_idx - 1) / 60;

        ev.t_post_min = ...
            ev.lever_on_t(laser_idx) / 60;

    end

    %% Pair each post-reward latency with preceding IRI

    n_pairs = min(numel(ev.IRI), numel(ev.ILI_post));

    ev.IRI_paired      = ev.IRI(1:n_pairs);
    ev.ILI_post_paired = ev.ILI_post(1:n_pairs);
    ev.t_paired_min    = ev.t_post_min(1:n_pairs);

end