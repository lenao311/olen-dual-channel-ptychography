function run_dataset(name, varargin)
%RUN_DATASET  Reconstruct one measurement set with the dual-channel rPIE engine.
%
%   run_dataset('20251118_82_focus_4')
%   run_dataset('20251118_82_focus_4', 'DataRoot', '/data/olen', ...
%                                     'OutRoot',  '/data/olen_results')
%   run_dataset('20251118_82_focus_4', 'Loop', 5, 'GPU', 0)   % quick CPU trial
%   run_dataset('20251118_82_focus_4', 'DryRun', true)        % check inputs only
%
%   Input layout (unzip the ScienceDB archives into one root):
%       <DataRoot>/<name>/set.txt
%       <DataRoot>/<name>/<k>/data/<i>.mat          variable: data
%       <DataRoot>/<name>/<k>/background/<i>.mat    variable: background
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
    assert(exist(fullfile(dataDir, 'set.txt'), 'file') == 2, 'run_dataset:noSet', ...
        'Missing scan-position file: %s', fullfile(dataDir, 'set.txt'));

    d = dir(dataDir);
    d = d([d.isdir] & ~ismember({d.name}, {'.', '..'}));
    if isempty(d)
        error('run_dataset:noExposures', 'No exposure sub-folders in %s', dataDir);
    end

    % ---- report ----
    fprintf('\n== %s ==\n', o.name);
    fprintf('   data      : %s\n', dataDir);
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
