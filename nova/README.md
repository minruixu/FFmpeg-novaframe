# ffmpeg-nova

A fork of FFmpeg (upstream tag n9.1, remote `upstream`) kept for one purpose: do the
video work of the owner's Mac with less heat. Longer run time is acceptable; redundant
computation is not; the output must stay the same.

Everything that is ours lives under `nova/`:

| Path | What |
|---|---|
| `nova/build.conf` | configure flags of this tree |
| `nova/build.sh <build_dir> [jobs]` | out-of-tree build; produces `<build_dir>/ffmpeg` and `ffprobe` |
| `nova/recipes/<task>.sh` | how each measured task invokes the build |
| `nova/lineages/<name>/` | journal and notebook of a search lineage |

External libraries (x264) are found through `PKG_CONFIG_PATH`. The binary is built with
`--enable-gpl` and is used only as a separate executable.

Changes to upstream files are made on lineage branches (`lin/<name>`), measured by the
evaluator in the sibling directory `ffmpeg-nova-lab`, and merged into `nova` only when
the measurement confirms them.
