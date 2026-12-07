function run_dataset(name, varargin)
%RUN_DATASET  Reconstruct one measurement set with the dual-channel rPIE engine.
%
%   run_dataset('20251118_82_focus_4')
%   run_dataset('20251118_82_focus_4', 'DataRoot', '/data/olen', ...
%                                     'OutRoot',  '/data/olen_results')
%   run_dataset('20251118_82_focus_4', 'Loop', 5, 'GPU', 0)   % quick CPU trial
%   run_dataset('20251118_82_focus_4', 'DryRun', true)        % check inputs only
%
%   Input layout (unzip the ScienceDB archives into one root; every archive
%   unpacks to <DataRoot>/<name>/ with the three siblings below):
%       <DataRoot>/<name>/<recon>/<k>/data/<i>.mat        variable: data
%       <DataRoot>/<name>/<recon>/<k>/background/1.mat    variable: background
%       <DataRoot>/<name>/circ_<suffix>/<k>/Mosaic_*.tif  empty-beam reference
%       <DataRoot>/<name>/<recon>.txt                     scan positions, 1 column
%   <recon>, circ_<suffix> and the text file are looked up in DATASET_CONFIG.
%
%   Output (written by cdi_two.m):
%       <OutRoot>/<name>/<prefix>_recoveredobject.mat   and 4 sibling files
%       where <prefix> = steplength+radius+steplength2+radius2, e.g. 8582447
%
%   See also DATASET_CONFIG, CDI_TWO.

    here = fileparts(mfilename('fullpath'));

    p = inputParser;
    p.addRequired('name', @(s) ischar(s) && ~isempty(s));
    p.addParameter('DataRoot', fullfile(pwd, 'data'),   @(s) ischar(s));
    p.addParameter('OutRoot',  fullfile(pwd, 'results'),@(s) ischar(s));
    p.addParameter('Loop',     100, @(x) isnumeric(x) && x > 0);
    p.addParameter('GPU',      [],  @(x) isempty(x) || islogical(x) || isnumeric(x));
    p.addParameter('DryRun',   false, @(x) islogical(x) || isnumeric(x));
    p.parse(name, varargin{:});
    o = p.Results;

    cfg     = dataset_config(o.name);
    dataDir = fullfile(o.DataRoot, o.name);

    % ---- input checks (fail fast, before the expensive part) ----
    assert(exist(dataDir, 'dir') == 7, 'run_dataset:noData', ...
        'Dataset directory not found: %s', dataDir);
    reconDir = fullfile(dataDir, cfg.reconDir);
    circDir  = fullfile(dataDir, cfg.circDir);
    posFile  = fullfile(dataDir, cfg.posFile);
    assert(exist(reconDir, 'dir') == 7, 'run_dataset:noRecon', ...
        'Diffraction folder not found: %s', reconDir);
    assert(exist(circDir, 'dir') == 7, 'run_dataset:noCirc', ...
        'Reference-beam folder not found: %s', circDir);
    assert(exist(posFile, 'file') == 2, 'run_dataset:noPos', ...
        'Missing scan-position file: %s', posFile);

    d = dir(reconDir);
    d = d([d.isdir] & ~ismember({d.name}, {'.', '..'}));
    if isempty(d)
        error('run_dataset:noExposures', 'No exposure sub-folders in %s', reconDir);
    end
    c = dir(circDir);
    c = c([c.isdir] & ~ismember({c.name}, {'.', '..'}));
    if numel(c) ~= numel(d)
        error('run_dataset:exposureMismatch', ...
            '%d exposure folders in %s but %d in %s', numel(d), reconDir, numel(c), circDir);
    end

    % ---- report ----
    fprintf('\n== %s ==\n', o.name);
    fprintf('   dataset   : %s\n', dataDir);
    fprintf('   recon     : %s\n', reconDir);
    fprintf('   reference : %s\n', circDir);
    fprintf('   positions : %s\n', posFile);
    fprintf('   exposures : %d sub-folders\n', numel(d));
    fprintf('   detector  : %d x %d, pixel %.2f um, z = %.4f m\n', ...
            cfg.M, cfg.N, cfg.pixelsize*1e6, cfg.finallyz);
    fprintf('   wavelength: %.0f / %.0f nm (year %d)\n', ...
            cfg.lambda*1e9, cfg.lambda2*1e9, cfg.year);
    fprintf('   step/radius: %d/%d px (fund.), %d/%d (harm.) -> prefix %d%d%d%d\n', ...
            cfg.steplength, cfg.radius, cfg.steplength2, cfg.radius2, ...
            cfg.steplength, cfg.radius, cfg.steplength2, cfg.radius2);
    fprintf('   output    : %s\n', fullfile(o.OutRoot, o.name));
    if o.DryRun
        fprintf('   [DryRun] inputs and parameters look fine; nothing was reconstructed.\n\n');
        return
    end

    % ---- hand over to the reconstruction script ----
    assignin('base', 'DATA_ROOT',  o.DataRoot);
    assignin('base', 'OUT_ROOT',   o.OutRoot);
    assignin('base', 'SET_NAME',   o.name);
    assignin('base', 'RECON_LOOP', o.Loop);
    assignin('base', 'RECON_GPU',  o.GPU);
    script = fullfile(here, 'cdi_two.m');
    assert(exist(script, 'file') == 2, 'run_dataset:noScript', ...
        'cdi_two.m not found next to run_dataset.m');
    fprintf('   running %s ...\n\n', script);
    evalin('base', sprintf('run(''%s'')', script));
end
