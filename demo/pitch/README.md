# The pitch GIF

`pitch.gif`: someone asks Claude for an ML pipeline on a DuckDB file
(customer churn, from modeldata's `mlc_churn`). The board draws the
pipeline as the script grows, new targets flying in from the terminal and
popping onto the canvas. Claude runs it, and the board shows the model
comparison table, the ROC curves and the variable importance chart
full-screen. About 27 s, 960 px, Nord dark, no sound.

`pitch.mp4` is the same take, without the lens, for LinkedIn and other sites that show GIFs
as stills: 1220 x 720, H.264 (yuv420p, 30 fps) with a silent AAC track.
Made from `assemble.py`'s `take.mp4` with ffmpeg:
`-crf 20 -pix_fmt yuv420p -movflags +faststart`, plus `anullsrc` for the track.

The board is a real recording of main and the numbers come from the real
run. The terminal is drawn afterwards, from scripted lines, as in take
five (v5). The board reads `_targetsboard.R` only at start or on Refresh
(#473), so that file is in place before the take, though the terminal
shows Claude writing it after `_targets.R`.

## Files
- `src/`: the pipeline (`_targets.R`, `functions.R`), the gt preview
  method (`_targetsboard.R`, until #472), and `make_db.R`, which writes
  `data/churn.duckdb`.
- `record.R`: makes the project in `C:/Users/Public/churn` (the board
  shows its path), drives the board with main's `demo/driver.R`, and
  logs the events. It writes `_targets.R` target by target.
- `assemble.py`: the terminal, the board framed, the whooshes and pops,
  the end card. Then the GIF, with `demo/gif.py`'s ffmpeg settings at 10 fps.
- `lens.py`: after `assemble.py`, a lens in the middle that magnifies the
  prompt while it is typed, fading out when it is submitted. Only those
  first 3.6 s change: `python lens.py <in.gif> <out.gif> <ffmpeg>`.

## Rebuilding
Needs main's `demo/` (for `driver.R` and `v3/assemble.py`), targetsboard
installed from main, and tidymodels, ranger, xgboost, duckdb, gt and
shinytest2. From a checkout of main:

```sh
export DEMO_DIR=demo DEMO_OUT=<build> PITCH_SRC=<this folder>/src NOT_CRAN=true
Rscript <this folder>/record.R
python <this folder>/assemble.py <build> demo <build>/pitch-raw.gif
python <this folder>/lens.py <build>/pitch-raw.gif <build>/pitch.gif <ffmpeg>
```
