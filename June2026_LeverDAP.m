%{

Lever Pressing ICSS Task 
Data Analysis Pipeline -- batch driver

Alex Maropakis
Northeastern University
Harvard Medical School, Sabatini Lab 

%}

clear; close all; clc 
addpath('./methods'); % required for processing methods 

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
            % S = load(processed);
            % raw = S.raw;  bin = S.bin;  t = S.t;  Fs = S.Fs;
            % fprintf("Loaded %s\n", processed);
            [raw, bin, t, Fs] = preprocess_signals(source);
        else
            [raw, bin, t, Fs] = preprocess_signals(source);
        end
        
        % extract all events/metrics for this session
        ev = extract_events(bin, Fs);

        sessions(end+1).name = name;
        sessions(end).folder = folder;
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
        sessions(end).press_dur_s = ev.press_dur_s;
        sessions(end).laser_dur_s = ev.laser_dur_s;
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

%%% Plotting 

%% Peak Detection QC
for s = sessions
    % disp(sessions) 

    [~, lever_peak_locs] = findpeaks(s.bin.Lever);
    [~, laser_peak_locs] = findpeaks(s.bin.Laser);

    % identify inter-bout gaps 
    max_ili_s = 2; 
    gap_mask = s.ILI_raw > max_ili_s;
    gap_start = s.lever_off_t(find(gap_mask));
    gap_end = s.lever_on_t(find(gap_mask)+1);
    gap_dur = gap_end - gap_start; 

    % zoom window (for plotting) 
    zoom_center_s = s.laser_on_t(min(30,s.n_laser)); % zoom in on n laser event 
    zoom_half_s = 10; % +/- window 
    zoom_win = [max(0, zoom_center_s - zoom_half_s), ...
        min(t(end), zoom_center_s + zoom_half_s)];
    
    % initialize figure 1
    fig1 = figure('Color','w','Position',[100 100 900 900]);

    % Plot lever raster 
    ax1 = subplot(4,1,1);
    plot(s.bin.Time, s.bin.Lever, 'Color', [0.85 0.85, 0.85], 'LineWidth', 0.5); hold on
    plot(s.bin.Time(lever_peak_locs), s.bin.Lever(lever_peak_locs), 'v', ...
        'MarkerSize',3,'MarkerFaceColor',CLR_LEVER,'MarkerEdgeColor',CLR_LEVER);
    ylabel('Lever Press Binary State');
    title(sprintf('Lever - %d presses detected', numel(lever_peak_locs)));
    ylim([-0.2 1.4]);
    xlim([0 s.bin.Time(end)]);
    box off;
    set(gca,'TickDir','out');
    set(gca,'YTick',[0 1],'YTickLabel',{'Off','On'});

    % Plot laser raster 
    ax2 = subplot(4,1,2);
    plot(s.bin.Time, s.bin.Laser, 'Color',[0.85 0.85 0.85],'LineWidth',0.5);
    hold on
    plot(s.bin.Time(laser_peak_locs),s.bin.Laser(laser_peak_locs),'v',...
        'MarkerSize',3,'MarkerFaceColor',CLR_LASER,'MarkerEdgeColor',CLR_LASER);
    ylabel('Laser Binary State');
    title(sprintf('Laser — %d events detected', numel(laser_peak_locs)));
    ylim([-0.2 1.4]); 
    xlim([0 s.bin.Time(end)]); 
    box off; 
    set(gca,'TickDir','out');
    set(gca,'YTick',[0 1],'YTickLabel',{'Off','On'});
    xlabel('Session Time (s)');

    % Plot zoomed overlay of lever and laser colocalization 
    ax3 = subplot(4,1,3);
    zoom_mask = s.bin.Time >= zoom_win(1) & s.bin.Time <= zoom_win(2);
    t_zoom = s.bin.Time(zoom_mask);

    patch([t_zoom; flipud(t_zoom)], ...
        [s.bin.Lever(zoom_mask); zeros(sum(zoom_mask),1)], ...
        CLR_LEVER, 'FaceAlpha' ,0.4,'EdgeColor' ,'none');
    hold on
    patch([t_zoom; flipud(t_zoom)], ...
        [s.bin.Laser(zoom_mask) * 0.8; zeros(sum(zoom_mask),1)], ...
        CLR_LASER, 'FaceAlpha', 0.4, 'EdgeColor', 'none');
    
    plot(t_zoom, s.bin.Lever(zoom_mask), 'Color', CLR_LEVER, 'LineWidth', 1.2);
    plot(t_zoom, s.bin.Laser(zoom_mask) * 0.8, 'Color', CLR_LASER, 'LineWidth', 1.2);

    lp_zoom = lever_peak_locs(s.bin.Time(lever_peak_locs) >= zoom_win(1) & s.bin.Time(lever_peak_locs) <= zoom_win(2));
    ls_zoom = laser_peak_locs(s.bin.Time(laser_peak_locs) >= zoom_win(1) & s.bin.Time(laser_peak_locs) <= zoom_win(2));

    plot(s.bin.Time(lp_zoom), s.bin.Lever(lp_zoom), 'v', ...
        'MarkerSize', 6, 'MarkerFaceColor', CLR_LEVER, 'MarkerEdgeColor', CLR_LEVER);
    plot(s.bin.Time(ls_zoom), s.bin.Laser(ls_zoom)*0.8, 'v',...
        'MarkerSize', 6, 'MarkerFaceColor', CLR_LASER, 'MarkerEdgeColor', CLR_LASER);
    
    ylabel('Binary State');
    xlabel('Session Time (s)');
    lg = legend({'Lever','Laser'}, 'Location', 'northwest','Box','on');
    annotation('textbox', ax3.Position .* [1 1 0.3 0.08] + [0 0.04 0 0], ...
        'String', sprintf('Mean laser dur: %.0f ms', mean(s.laser_dur_s)*1000), ...
        'FitBoxToText','on','EdgeColor','none', ...
        'FontSize',9,'Color',CLR_LASER,'Units','normalized');
    title(sprintf('Zoom: %.0f – %.0f s into Session Time', zoom_win(1), zoom_win(2)));
    box off; 
    set(gca,'TickDir','out');
    set(gca,'YTick',[0 0.8 1],'YTickLabel',{'Off','Laser On','Lever On'});
    
    % Lever raster with inter-bout gaps overlaid in color 
    ax4 = subplot(4,1,4);
    plot(s.bin.Time, s.bin.Lever, 'Color',[0.85 0.85 0.85],'LineWidth',0.5); 
    hold on
    for g = 1:numel(gap_start)
        patch([gap_start(g) gap_end(g) gap_end(g) gap_start(g)], ...
            [-0.2 -0.2 1.4 1.4], CLR_GAP, ...
            'FaceAlpha',0.3,'EdgeColor',CLR_GAP,'EdgeAlpha',0.4);
    end
    ylabel('Lever Press State');
    title(sprintf('Inter-Bout Gaps >%.0f s  (n = %d,  mean = %.1f s)', ...
        max_ili_s, sum(gap_mask), mean(gap_dur)));
    ylim([-0.2 1.4]); 
    xlim([0 s.bin.Time(end)]); 
    box off; 
    set(gca,'TickDir','out');
    set(gca,'YTick',[0 1],'YTickLabel',{'Off','On'});
    xlabel('Session Time (s)');

    sgtitle('Peak Detection','FontWeight','bold');

    outdir = s.folder; 

    save_fig(fig1, outdir, name, '1_PeakDetectionQC');

end

%% Session paramerers over time 



%% Session summary 


%% Peri-event rasters 



%% Statistics? 