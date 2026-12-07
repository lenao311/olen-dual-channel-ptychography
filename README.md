# Reconstruction and analysis code

Code accompanying the manuscript

> **Simultaneous multi-order ptychography for joint characterization of linear and
> nonlinear optical responses**
> Yimin Deng, Wei Cao
> *Optics and Lasers in Engineering*, manuscript no. OLEN-D-26-03252

Raw experimental data: Science Data Bank, [10.57760/sciencedb.01cuc](https://doi.org/10.57760/sciencedb.01cuc)
(CSTR `31253.11.sciencedb.01cuc`), 6 measurement sets, 38.9 GB.

---

## 1. What is here

| File | Role |
|---|---|
| `run_dataset.m` | Entry point. Checks inputs, prints the resolved configuration, then runs the reconstruction. |
| `dataset_config.m` | One table row per measurement set: detector geometry, wavelength, scan step, probe radius. |
| `cdi_two.m` | Dual-channel rPIE driver: reads the frames, stitches them onto the detector plane, runs the iterative engine, writes the results. |
| `rPIE_0918_two.m` | rPIE engine (two channels, shared object update). |
| `rPIE_0918_n.m` | Single-channel rPIE variant (optional; used for the separate single-order reconstructions in the supplementary material). |
| `ptychography_stitchmat_singleBG.m` | Stitches the sub-exposures of each frame; subtracts the background. |
| `stitch_data.m` | Pixel-wise stitching of three exposures onto one `M x N` frame + square root. |
| `read_data.m` | Reads the reference-beam frames. |
| `set_pos.m` | Builds the scan-position grid from `set.txt`. |
| `sunwrap.m` | Phase unwrapping (third-party, see `NOTICE.md`). Used by `chi_extract.m` for the SiO2 data; not used for the BBO data. |
| `chi_extract.m` | Extracts the effective index `n_2w` and the relative susceptibility `arg(chi^(2))` from the reconstructed fields; produces Figs. 5 and S4. |

## 2. Requirements

* MATLAB **R2020a** or newer (`cdi_two.m` writes the convergence curve with
  `exportgraphics`, introduced in R2020a). No toolbox is required beyond base
  MATLAB unless you enable the GPU path.
* RAM: **>= 32 GB** for the 2048 x 2048 reconstructions (the engine keeps several
  complex single matrices of that size).
* GPU: optional. With a CUDA-capable GPU (and the Parallel Computing Toolbox) the
  reconstruction is roughly one order of magnitude faster. Without a GPU,
  pass `'GPU', 0`.
* Disk: allow ~2 GB per dataset for the `*.mat` outputs.

## 2b. Data layout and paths (read this before running)

The six archives on ScienceDB (`10.57760/sciencedb.01cuc`) unzip into six
folders named after the measurement, and **each folder holds the same three
siblings**: the diffraction frames, the empty-beam reference and the scan
positions. Nothing else is needed.

```
<DataRoot>/                              <- the folder you unzip into
└── 20251118_82_focus_4/                 <- SET_NAME (identical to the archive name)
    ├── 82_focus_4/                      <- cfg.reconDir : diffraction frames
    │   ├── 0.025/                       <- exposure (folder name = exposure time)
    │   │   ├── data/1.mat ... 441.mat   <- variable "data",  single frame each
    │   │   └── background/1.mat         <- variable "background", one per exposure
    │   ├── 0.151/  ...
    │   └── 0.751/  ...
    ├── circ_82_4/                       <- cfg.circDir : empty-beam reference
    │   ├── 0.025/Mosaic_1_1.tif ... Mosaic_1_20.tif   (reference signal)
    │   ├── 0.025/Mosaic_2_1.tif ... Mosaic_2_20.tif   (reference background)
    │   ├── 0.151/  ...  └── 0.751/  ...
    ├── 82_focus_4.txt                   <- cfg.posFile : scan positions
    ├── README.md                        (per-archive notes, not read by the code)
    └── FILES.txt                        (file list + md5, not read by the code)
```

The scan-position file is plain text, **one column, in um, `N-1` rows**: the
first scan point is not written, `set_pos.m` rebuilds the full `n x n` grid from
the step sizes. 441 frames correspond to a `21 x 21` scan, 729 to `27 x 27`.

The 2025 sets store `2048 x 2048` frames; the two 2023 sets store
`2040 x 2048` frames and `cdi_two.m` keeps the first 2040 columns, so the
reconstruction plane is `2040 x 2040`.

### Folder names per dataset

`dataset_config.m` is the single source of truth for these names. If an archive
is unpacked under a different name, edit that file (not the scripts).

| `SET_NAME` (folder) | `reconDir` | `circDir` | `posFile` | exposures | frames / exposure | detector |
|---|---|---|---|---|---|---|
| `20230930_48_focus_1` | `48_focus_1` | `circ_48` | `48_focus_1.txt` | 0.01 / 0.06 / 0.31 | 729 | 2040 x 2048 |
| `20231017_48_focus_2` | `48_focus_2` | `circ_48_2` | `48_focus_2.txt` | 0.01 / 0.06 / 0.31 | 729 | 2040 x 2048 |
| `20251106_400_focus_1` | `400_focus_1` | `circ_400` | `400_focus_1.txt` | 0.015 / 0.091 / 0.451 | 441 | 2048 x 2048 |
| `20251106_84_focus_2` | `84_focus_2` | `circ_84_2` | `84_focus_2.txt` | 0.012 / 0.072 / 0.361 | 441 | 2048 x 2048 |
| `20251118_82_focus_4` | `82_focus_4` | `circ_82_4` | `82_focus_4.txt` | 0.025 / 0.151 / 0.751 | 441 | 2048 x 2048 |
| `20251119_82_focus_3` | `82_focus_3` | `circ_82_3` | `82_focus_3.txt` | 0.025 / 0.151 / 0.751 | 441 | 2048 x 2048 |

### How the paths are resolved

Nothing is hard-coded. `run_dataset` and `cdi_two.m` build every path from three
values:

```
datasetDir = fullfile(DataRoot, SET_NAME)                  % the unzipped folder
reconDir   = fullfile(datasetDir, cfg.reconDir)            % diffraction frames
circDir    = fullfile(datasetDir, cfg.circDir)             % empty-beam reference
posFile    = fullfile(datasetDir, cfg.posFile)             % scan positions
```

`DataRoot` defaults to `./data` and is set with `run_dataset(..., 'DataRoot', ...)`.
The three folder names come from `dataset_config(SET_NAME)`. The reconstruction
stops immediately with a clear message if any of them is missing.

### Unzip

```bash
mkdir -p data && cd data
unzip 'OLEN_D26_03252_raw_*.zip'          # macOS / Linux
# PowerShell:  Expand-Archive .\OLEN_D26_03252_raw_20251118_82_focus_4.zip -DestinationPath .\data
```

### Check the tree before reconstructing

```matlab
run_dataset('20251118_82_focus_4', 'DataRoot', './data', 'DryRun', true);
```

Expected output (seconds, nothing is reconstructed):

```
== 20251118_82_focus_4 ==
   dataset   : ./data/20251118_82_focus_4
   recon     : ./data/20251118_82_focus_4/82_focus_4
   reference : ./data/20251118_82_focus_4/circ_82_4
   positions : ./data/20251118_82_focus_4/82_focus_4.txt
   exposures : 3 sub-folders
   detector  : 2048 x 2048, pixel 11.00 um, z = 0.0510 m
   wavelength: 800 / 266 nm (year 2025)
   step/radius: 8/58 px (fund.), 24/47 (harm.) -> prefix 8582447
   output    : ./results/20251118_82_focus_4
```

### If the tree does not match

| Message | Meaning | Fix |
|---|---|---|
| `cdi_two:noRecon` / `run_dataset:noRecon` | `<dataset>/<reconDir>/` missing | check the unzipped folder name against the table above |
| `cdi_two:noCirc` / `run_dataset:noCirc` | `<dataset>/circ_<suffix>/` missing | the archive must be unzipped whole, not only `<recon>/` |
| `cdi_two:noPos` / `run_dataset:noPos` | `<dataset>/<recon>.txt` missing | the position file is a **sibling** of `<recon>/`, not inside it |
| `run_dataset:exposureMismatch` | `<recon>/` and `circ_*/` hold different numbers of exposure folders | re-unzip that dataset |
| `ptychography_stitchmat_singleBG:noFrames` | `<recon>/<exp>/data/` has no `*.mat` | incomplete copy or partial unzip |

A quick manual check of one dataset is enough for all six:

```bash
ls data/20251118_82_focus_4                 # 82_focus_4  circ_82_4  82_focus_4.txt  README.md  FILES.txt
ls data/20251118_82_focus_4/82_focus_4      # 0.025  0.151  0.751
ls data/20251118_82_focus_4/circ_82_4/0.025 # Mosaic_1_*.tif  Mosaic_2_*.tif
awk 'END{print NR}' data/20251118_82_focus_4/82_focus_4.txt   # 440 rows
```

## 3. Quick start

```matlab
% 1. unzip the six archives into one root, e.g. ./data
%    (layout, folder names and troubleshooting: see section 2b)

% 2. add this folder to the MATLAB path
addpath('/path/to/this/repo');

% 3. dry run: checks the tree and prints the resolved parameters (seconds)
run_dataset('20251118_82_focus_4', 'DataRoot', './data', 'DryRun', true);

% 4. full reconstruction (hours; use 'Loop', 5 first to sanity-check one set)
run_dataset('20251118_82_focus_4', 'DataRoot', './data', 'OutRoot', './results');
```

Results are written to `./results/<dataset>/` as five `.mat` files plus the
error-curve figure, all sharing a prefix
(`<steplength><radius><steplength2><radius2>`, e.g. `8582447_`):

```
<prefix>_recoveredobject.mat    object,       fundamental channel (complex single)
<prefix>_recoveredlight.mat     illumination, fundamental channel (complex single)
<prefix>_recoveredobject2.mat   object,       harmonic channel    (complex single)
<prefix>_recoveredlight2.mat    illumination, harmonic channel    (complex single)
<prefix>_ESE.mat                squared error per iteration
<prefix>_ESE.fig/.png/.pdf      convergence curve
```

## 4. Measurement sets

| Dataset | Sample | `lambda / lambda2` | Detector | pixel | z | step / radius (fund.) | step / radius (harm.) | Used in |
|---|---|---|---|---|---|---|---|---|
| `20230930_48_focus_1` | #48, BBO | 800 / 400 nm | 2040 x 2048 | 6.5 um | 65 mm | 9 / 35 | 18 / 70 | Fig. S4 |
| `20231017_48_focus_2` | #48, BBO | 800 / 400 nm | 2040 x 2048 | 6.5 um | 65 mm | 9 / 35 | 18 / 70 | Fig. 1, Fig. 2 |
| `20251106_400_focus_1` | 800/400 nm set | 800 / 400 nm | 2048 x 2048 | 11 um | 51 mm | 8 / 58 | 16 / 116 | Fig. 3, Fig. 4 |
| `20251106_84_focus_2` | #84 | 800 / 266 nm | 2048 x 2048 | 11 um | 51 mm | 8 / 58 | 24 / 47 | Fig. 3, Fig. 4 |
| `20251118_82_focus_4` | #82, SiO2 | 800 / 266 nm | 2048 x 2048 | 11 um | 51 mm | 8 / 58 | 24 / 47 | Fig. 5 |
| `20251119_82_focus_3` | #82, SiO2 | 800 / 266 nm | 2048 x 2048 | 11 um | 51 mm | 8 / 58 | 24 / 47 | Supp. |

`dataset_config.m` is the single source of truth for these numbers; update it if you
re-analysis a set with different parameters.

## 5. Reproducing the figures

```matlab
% Fig. 5 (SiO2, 800/266 nm) from 20251118_82_focus_4
run_dataset('20251118_82_focus_4', 'DataRoot', './data', 'OutRoot', './results');

% Fig. S4 (BBO, 800/400 nm) from 20230930_48_focus_1
run_dataset('20230930_48_focus_1', 'DataRoot', './data', 'OutRoot', './results');

% then, in the same session (or by setting the three variables yourself):
DATA_ROOT = './results';       % where the recovered fields live
OUT_ROOT  = './figures';
SET_NAME  = '20251118_82_focus_4';
chi_extract
```

`chi_extract.m` has two unwrapping modes that matter:

* SiO2 data (`800/266 nm`): `unwrapMode = 'sunwrap'` — needs `sunwrap.m` on the path.
* BBO data (`800/400 nm`): `unwrapMode = 'none'` — the phase is single-island and
  spatially wrapped; it is compared through a circular mean instead of being
  spatially unwrapped (see the manuscript, Sec. 4).

## 6. Notes on the implementation

* The reconstruction is *not* seeded from the true object: the object guess is flat
  and the probe guess is a circular aperture of radius `radius` / `radius2`.
* `stitch_data(65000, ...)` saturates the stitch at 65000 counts; this number is
  fixed for all datasets and matches the camera settings used in the experiments.
* `use_gpu` is resolved automatically (`[]`), or forced with `'GPU', 0|1`.
* Iteration count defaults to 100 (`'Loop'`); the manuscript uses 100.

## 7. License and attribution

* Code written by the authors: **MIT** (see `LICENSE`).
* `sunwrap.m` is a third-party reference implementation and is **not** covered by
  the MIT license — see `NOTICE.md` for its copyright and the citation to use.

## 8. Citation

If you use this code, please cite the manuscript and the archived code release:

> Deng, Y., & Cao, W. (2026). *Reconstruction and analysis code for
> "Simultaneous multi-order ptychography for joint characterization of linear
> and nonlinear optical responses"* (v1.0.2). Zenodo.
> https://doi.org/10.5281/zenodo.24938494

The concept DOI https://doi.org/10.5281/zenodo.24767571 always resolves to the
latest version; the version DOI https://doi.org/10.5281/zenodo.24938494 pins
v1.0.2 (record: https://zenodo.org/records/24938494), which supersedes
v1.0.1 (https://doi.org/10.5281/zenodo.24768502) and
v1.0.0 (https://doi.org/10.5281/zenodo.24767572).

When using the raw diffraction data, cite the ScienceDB dataset record as well
(DOI 10.57760/sciencedb.01cuc), and when `sunwrap.m` is used, cite the
phase-unwrapping paper listed in `NOTICE.md`.
