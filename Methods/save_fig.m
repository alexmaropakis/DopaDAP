function save_fig(fig, outdir, name, tag)

    outdir = char(outdir);
    name   = char(name);
    tag    = char(tag);

    base = fullfile(outdir, [name '_' tag]);

    if ~isfolder(outdir)
        mkdir(outdir);
    end

    % PNG (high-res raster)
    print(fig, [base '.png'], '-dpng', '-r600');

    % PDF (vector)
    print(fig, [base '.pdf'], '-dpdf');

end