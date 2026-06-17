function fig = plot_peak_qc(session, outdir, opts)
%PLOT_PEAK_QC  QC plot using sessions struct only

    arguments
        session struct
        outdir char
        opts.MAX_ILI_S double = 2
        opts.ZOOM_HALF_S double = 5
        opts.ZOOM_EVENT double = 5
        opts.CLR_LEVER = [0 0 0]
        opts.CLR_LASER = [0 0.4 1]
        opts.CLR_GAP   = [1 0.4 0.4]
        opts.save logical = true
    end

    bin = session.bin;
    ev  = session.ev;
    t   = session.t;
    name = session.name;

    %% ---------------- Peak detection (binary-consistent) ----------------
    lever_peak_locs = find(diff([0; bin.Lever]) == 1);
    laser_peak_locs = find(diff([0; bin.Laser]) == 1);

    %% ---------------- Inter-bout gaps ----------------
    gap_start = [];
    gap_end   = [];

    if isfield(ev,'lever_on_t') && isfield(ev,'lever_off_t')

        ILI_raw  = ev.lever_on_t(2:end) - ev.lever_off_t(1:end-1);
        gap_mask = ILI_raw > opts.MAX_ILI_S;

        gidx = find(gap_mask);
        gidx = gidx(gidx < numel(ev.lever_on_t));

        gap_start = ev.lever_off_t(gidx);
        gap_end   = ev.lever_on_t(gidx + 1);
    end

    %% ---------------- Zoom ----------------
    if isfield(ev,'laser_on_t') && ~isempty(ev.laser_on_t)
        n_laser = numel(ev.laser_on_t);
        zoom_centre = ev.laser_on_t(min(opts.ZOOM_EVENT, n_laser));
    else
        zoom_centre = t(round(end/2));
    end

    zoom_win = [max(0, zoom_centre - opts.ZOOM_HALF_S), ...
                min(t(end), zoom_centre + opts.ZOOM_HALF_S)];

    %% ---------------- Figure ----------------
    fig = figure('Color','w','Position',[100 100 900 900]);

    %% ================= LEVER =================
    subplot(4,1,1);
    plot(t, bin.Lever, 'Color',[0.85 0.85 0.85]); hold on

    plot(t(lever_peak_locs), bin.Lever(lever_peak_locs), 'v', ...
        'MarkerSize',3,'MarkerFaceColor',opts.CLR_LEVER);

    ylabel('Lever');
    title(sprintf('Lever — %d presses', numel(lever_peak_locs)));
    ylim([-0.2 1.4]); xlim([0 t(end)]);
    set(gca,'YTick',[0 1],'YTickLabel',{'Off','On'}); box off;

    %% ================= LASER =================
    subplot(4,1,2);
    plot(t, bin.Laser, 'Color',[0.85 0.85 0.85]); hold on

    plot(t(laser_peak_locs), bin.Laser(laser_peak_locs), 'v', ...
        'MarkerSize',3,'MarkerFaceColor',opts.CLR_LASER);

    ylabel('Laser');
    title(sprintf('Laser — %d events', numel(laser_peak_locs)));
    ylim([-0.2 1.4]); xlim([0 t(end)]);
    set(gca,'YTick',[0 1],'YTickLabel',{'Off','On'}); box off;
    xlabel('Time (s)');

    %% ================= ZOOM =================
    subplot(4,1,3);

    zoom_mask = t >= zoom_win(1) & t <= zoom_win(2);
    t_zoom = t(zoom_mask);

    patch([t_zoom; flipud(t_zoom)], ...
          [bin.Lever(zoom_mask); zeros(sum(zoom_mask),1)], ...
          opts.CLR_LEVER, 'FaceAlpha',0.3,'EdgeColor','none'); hold on

    patch([t_zoom; flipud(t_zoom)], ...
          [bin.Laser(zoom_mask)*0.8; zeros(sum(zoom_mask),1)], ...
          opts.CLR_LASER, 'FaceAlpha',0.3,'EdgeColor','none');

    plot(t_zoom, bin.Lever(zoom_mask), 'Color',opts.CLR_LEVER,'LineWidth',1.2);
    plot(t_zoom, bin.Laser(zoom_mask)*0.8, 'Color',opts.CLR_LASER,'LineWidth',1.2);

    lp_zoom = lever_peak_locs(t(lever_peak_locs) >= zoom_win(1) & ...
                              t(lever_peak_locs) <= zoom_win(2));

    ls_zoom = laser_peak_locs(t(laser_peak_locs) >= zoom_win(1) & ...
                              t(laser_peak_locs) <= zoom_win(2));

    plot(t(lp_zoom), bin.Lever(lp_zoom), 'v','MarkerSize',6, ...
        'MarkerFaceColor',opts.CLR_LEVER);

    plot(t(ls_zoom), bin.Laser(ls_zoom)*0.8, 'v','MarkerSize',6, ...
        'MarkerFaceColor',opts.CLR_LASER);

    ylabel('State'); xlabel('Time (s)');
    xlim(zoom_win); ylim([-0.15 1.1]); box off;

    title(sprintf('Zoom: %.1f–%.1f s', zoom_win(1), zoom_win(2)));

    %% ================= GAPS =================
    subplot(4,1,4);
    plot(t, bin.Lever, 'Color',[0.85 0.85 0.85]); hold on

    for g = 1:numel(gap_start)
        patch([gap_start(g) gap_end(g) gap_end(g) gap_start(g)], ...
              [-0.2 -0.2 1.4 1.4], opts.CLR_GAP, ...
              'FaceAlpha',0.25,'EdgeColor','none');
    end

    ylabel('Lever');
    xlabel('Time (s)');
    xlim([0 t(end)]);
    ylim([-0.2 1.4]);
    set(gca,'YTick',[0 1],'YTickLabel',{'Off','On'}); box off;

    title(sprintf('Inter-bout gaps > %.1f s', opts.MAX_ILI_S));

    sgtitle(sprintf('%s QC', name),'FontWeight','bold');

    %% ================= SAVE =================
    if opts.save
        if ~exist(outdir,'dir'), mkdir(outdir); end
        saveas(fig, fullfile(outdir, name + "_peakQC.png"));
    end
end