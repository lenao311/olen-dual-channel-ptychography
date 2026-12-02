# Third-party notice

This repository contains one file that is **not** authored by us and is **not**
covered by the MIT license in `LICENSE`.

## `sunwrap.m`

* **What it is**: reference implementation of the magnitude-sorted list,
  multi-clustering phase-unwrapping algorithm.
* **Author**: Florian Maier.
* **Copyright**: `Copyright (c) 2014 The University of Texas M. D. Anderson
  Cancer Center`. The original file carries no license text; it is redistributed
  here unmodified, with its copyright and author header intact, solely so that
  the reconstruction results in the manuscript can be reproduced.
* **Used by**: `chi_extract.m`, only when `unwrapMode = 'sunwrap'` (the fused-silica
  data set, 800/266 nm). It is **not** used by `cdi_two.m` and not used for the
  BBO data set, where `unwrapMode = 'none'`.
* **If you redistribute this repository**, keep this notice and the original
  header. If you need explicit terms, obtain the file from its original
  distribution or contact the copyright holder.
* **Please cite**:

  > F. Maier, D. Fuentes, J. S. Weinberg, J. D. Hazle, R. J. Stafford,
  > "Robust phase unwrapping for MR temperature imaging using a
  > magnitude-sorted list, multi-clustering algorithm,"
  > *Magnetic Resonance in Medicine* **73**(4), 1662-1668 (2015).
  > doi:[10.1002/mrm.25279](https://doi.org/10.1002/mrm.25279)

  (This is reference [37] / `Maier2015` in the manuscript.)

If `sunwrap.m` is removed, `chi_extract.m` still runs for the BBO data set
(`unwrapMode = 'none'`); for the fused-silica data set it will error with a
message telling you to either add `sunwrap.m` or switch to `unwrapMode = 'matlab'`.
