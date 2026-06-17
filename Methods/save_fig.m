function save_fig(fig,outdir,name,tag)
    outdir=char(outdir);
    name=char(name);
    tag=char(tag);

    base=fullfile(outdir,[name '_' tag]);

    saveas(fig, [base '.png'], 'Resolution', 600);
    exportgraphics(fig, [base '.pdf'], 'ContentType', 'vector');
end
