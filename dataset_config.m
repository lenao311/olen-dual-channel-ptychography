function cfg = dataset_config(name)
%DATASET_CONFIG  Acquisition and reconstruction parameters for each dataset.
%
%   cfg = dataset_config('20251118_82_focus_4')
%
%   Every field below is the value used for the corresponding measurement in
%   the manuscript "Simultaneous multi-order ptychography for joint
%   characterization of linear and nonlinear optical responses"
%   (Optics and Lasers in Engineering, OLEN-D-26-03252).
%
%   Fields
%     lambda, lambda2   fundamental and harmonic wavelength [m]
%     year              acquisition year (kept for bookkeeping/traceability)
%     M, N              detector-plane samples after stitching
%     pixelsize         camera pixel pitch [m]
%     finallyz          sample-to-detector distance z [m]
%     steplength        scan step used in the rPIE update, fundamental [um]
%     radius            initial probe radius, fundamental [pixel]
%     steplength2       scan step, harmonic channel [um]
%     radius2           initial probe radius, harmonic channel [pixel]

    switch name
        case '20230930_48_focus_1'      % sample #48, BBO, 800/400 nm
            cfg = mk(2023, 800e-9, 400e-9, 2040, 2048, 6.5e-6, 0.065, 9, 35, 18,  70);
        case '20231017_48_focus_2'      % sample #48, BBO, 800/400 nm
            cfg = mk(2023, 800e-9, 400e-9, 2040, 2048, 6.5e-6, 0.065, 9, 35, 18,  70);
        case '20251106_400_focus_1'     % 800/400 nm, 11 um pixel
            cfg = mk(2025, 800e-9, 400e-9, 2048, 2048, 11e-6, 0.051, 8, 58, 16, 116);
        case '20251106_84_focus_2'      % sample #84, 800/266 nm
            cfg = mk(2025, 800e-9, 266e-9, 2048, 2048, 11e-6, 0.051, 8, 58, 24,  47);
        case '20251118_82_focus_4'      % sample #82, 800/266 nm
            cfg = mk(2025, 800e-9, 266e-9, 2048, 2048, 11e-6, 0.051, 8, 58, 24,  47);
        case '20251119_82_focus_3'      % sample #82, 800/266 nm
            cfg = mk(2025, 800e-9, 266e-9, 2048, 2048, 11e-6, 0.051, 8, 58, 24,  47);
        otherwise
            error('dataset_config:unknownDataset', ...
                  ['Unknown dataset "%s". Known: 20230930_48_focus_1, 20231017_48_focus_2, ' ...
                   '20251106_400_focus_1, 20251106_84_focus_2, 20251118_82_focus_4, ' ...
                   '20251119_82_focus_3'], name);
    end
    cfg.name = name;
end

function c = mk(year, lambda, lambda2, M, N, px, z, s1, r1, s2, r2)
    c = struct('year', year, 'lambda', lambda, 'lambda2', lambda2, ...
               'M', M, 'N', N, 'pixelsize', px, 'finallyz', z, ...
               'steplength', s1, 'radius', r1, ...
               'steplength2', s2, 'radius2', r2);
end
