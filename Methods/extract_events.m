function ev = extract_events(bin, Fs, opts)

    arguments
        bin table
        Fs  (1,1) double
        opts.max_ili_s    (1,1) double = 2
        opts.refractory_s (1,1) double = 0.75
        opts.reward_win_s (1,1) double = 0.6
        opts.rate_win_min (1,1) double = 1
    end

    %% Event detection
    ev.lever_on_idx  = find(diff([0; bin.Lever]) ==  1);
    ev.lever_off_idx = find(diff([bin.Lever; 0]) == -1);

    ev.laser_on_idx  = find(diff([0; bin.Laser]) ==  1);
    ev.laser_off_idx = find(diff([bin.Laser; 0]) == -1);

    ev.lever_on_t  = bin.Time(ev.lever_on_idx);
    ev.lever_off_t = bin.Time(ev.lever_off_idx);
    ev.laser_on_t  = bin.Time(ev.laser_on_idx);
    ev.laser_off_t = bin.Time(ev.laser_off_idx);

    ev.press_dur_s = ev.lever_off_t - ev.lever_on_t + 1/Fs;
    ev.laser_dur_s = ev.laser_off_t - ev.laser_on_t + 1/Fs;

    ev.n_lever = numel(ev.lever_on_t);
    ev.n_laser = numel(ev.laser_on_t);

    %% ILI (RAW + MASK) 
    ev.ILI_raw  = ev.lever_on_t(2:end) - ev.lever_off_t(1:end-1);
    ev.ILI_mask = ev.ILI_raw <= opts.max_ili_s;
    ev.ILI      = ev.ILI_raw(ev.ILI_mask);

    %% IRI
    ev.IRI = diff(ev.laser_on_t);

    %% LASER PRESS FLAG
    ev.laser_press_flag = false(ev.n_lever, 1);

    for i = 1:ev.n_laser
        ev.laser_press_flag = ev.laser_press_flag | ...
            (ev.lever_on_t >= ev.laser_on_t(i) & ...
             ev.lever_on_t <= ev.laser_off_t(i));
    end

    %% LASER INDEXING
    ev.laser_idx = find(ev.laser_press_flag);
    ev.laser_idx = ev.laser_idx(ev.laser_idx > 2 & ev.laser_idx < ev.n_lever);

    pre_mask = ev.laser_idx > 2 & ...
        ~ev.laser_press_flag(ev.laser_idx - 1) & ...
        ~ev.laser_press_flag(ev.laser_idx - 2);

    ev.laser_idx = ev.laser_idx(pre_mask);

    %% PRE / POST 
    if isempty(ev.laser_idx)

        ev.ILI_pre  = [];
        ev.ILI_post = [];
        ev.t_pre_min = [];
        ev.t_post_min = [];

    else

        ev.ILI_pre = ev.lever_on_t(ev.laser_idx) - ev.lever_on_t(ev.laser_idx - 1);

        ev.ILI_post = ev.lever_on_t(ev.laser_idx + 1) - ev.lever_on_t(ev.laser_idx);

        ev.t_pre_min  = ev.lever_on_t(ev.laser_idx - 1) / 60;
        ev.t_post_min = ev.lever_on_t(ev.laser_idx) / 60;

    end

    %% PAIRING
    n_pairs = min(numel(ev.IRI), numel(ev.ILI_post));

    ev.IRI_paired      = ev.IRI(1:n_pairs);
    ev.ILI_post_paired = ev.ILI_post(1:n_pairs);
    ev.t_paired_min    = ev.t_post_min(1:n_pairs);

    %% SLIDING WINDOW RATE 
    win_s = opts.rate_win_min * 60;

    ev.rate_time = zeros(ev.n_lever, 1);
    ev.rate_val  = zeros(ev.n_lever, 1);

    for i = 1:ev.n_lever
        t0 = ev.lever_on_t(i);
        ev.rate_val(i) = sum(ev.lever_on_t >= t0 & ev.lever_on_t < t0 + win_s) / win_s;
        ev.rate_time(i) = t0 / 60;
    end

    % Normalization block
    ev.lever_on_t  = double(ev.lever_on_t);
    ev.lever_off_t = double(ev.lever_off_t);
    ev.laser_on_t  = double(ev.laser_on_t);
    ev.laser_off_t = double(ev.laser_off_t);

    ev.ILI         = double(ev.ILI);
    ev.ILI_raw     = double(ev.ILI_raw);
    ev.IRI         = double(ev.IRI);

    ev.ILI_pre     = double(ev.ILI_pre);
    ev.ILI_post    = double(ev.ILI_post);

    ev.rate_time   = double(ev.rate_time);
    ev.rate_val    = double(ev.rate_val);

    ev.press_dur_s = double(ev.press_dur_s);
    ev.laser_dur_s = double(ev.laser_dur_s);

end