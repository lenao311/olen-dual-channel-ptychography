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

## 2b. Data layout expected by the code

Each archived dataset (see `dataset_config.m` for the folder names per set):

| Path | Content |
|---|---|
| `<dataset>/<recon>/<exp>/data/<i>.mat` | single raw frame, variable `data` |
| `<dataset>/<recon>/<exp>/background/1.mat` | background frame of that exposure, variable `background` |
| `<dataset>/circ_<suffix>/<exp>/Mosaic_1_k.tif` | empty-beam reference, signal (20 frames) |
| `<dataset>/circ_<suffix>/<exp>/Mosaic_2_k.tif` | empty-beam reference, background (20 frames) |
| `<dataset>/<recon>.txt` | scan positions, one column in um, `N-1` rows (first point omitted) |

`<exp>` is an exposure time such as `0.025`, `0.151`, `0.751`. The 2025 sets
have 441 frames (`21 x 21`) per exposure on a `2048 x 2048` detector; the two
2023 sets have 729 frames (`27 x 27`) on `2040 x 2048`. The reference mosaics
are averaged and merged into the empty-beam amplitude used during the first 20
iterations; they are not part of the object reconstruction itself.

## 3. Quick start

```matlab
% 1. unzip the ScienceDB archives into one root, e.g. ./data
%    every archive unpacks to a single dataset folder with three siblings:
%      data/20251118_82_focus_4/82_focus_4/0.025/data/1.mat ... 441.mat   (data)
%      data/20251118_82_focus_4/82_focus_4/0.025/background/1.mat (background)
%      data/20251118_82_focus_4/82_focus_4/{0.151, 0.751}/...  (3 exposures)
%      data/20251118_82_focus_4/circ_82_4/0.025/Mosaic_1_1.tif ... (reference)
%      data/20251118_82_focus_4/82_focus_4.txt   (scan positions, one column)
%    the folder names are looked up per dataset in dataset_config.m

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
> and nonlinear optical responses"* (v1.0.0). Zenodo.
> https://doi.org/10.5281/zenodo.24767571

The concept DOI https://doi.org/10.5281/zenodo.24767571 always resolves to the latest version;
the version DOI https://doi.org/10.5281/zenodo.24767572 pins v1.0.0
(record: https://zenodo.org/records/24767572).

When using the raw diffraction data, cite the ScienceDB dataset record as well
(DOI to be added once registered), and when `sunwrap.m` is used, cite the
phase-unwrapping paper listed in `NOTICE.md`.
