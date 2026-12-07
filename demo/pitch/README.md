# The pitch GIF

`pitch.gif`: someone asks Claude for an ML pipeline on a DuckDB file
(customer churn, from modeldata's `mlc_churn`). The board draws the
pipeline as the script grows, new targets flying in from the terminal and
popping onto the canvas, and Claude adds a Quarto report. Claude runs it,
and the board shows the model comparison table, the ROC curves, the
variable importance chart and the rendered report, scrolled top to bottom,
full-screen. A lens magnifies the prompt while it is typed. About 33 s,
960 px, Nord dark, no sound. Recorded on targetsboard 0.5.0.

`pitch.mp4` is the same take, lens included, for LinkedIn and other sites
that show GIFs as stills: 1220 x 720, H.264 (yuv420p, 30 fps) with a silent
AAC track. `lens.py` makes it from `assemble.py`'s `take.mp4`
(`-crf 20 -pix_fmt yuv420p -movflags +faststart`, plus `anullsrc`).

The board is a real recording of main and the numbers come from the real
run. The terminal is drawn afterwards, from scripted lines, as in take
five (v5). The board reads `_targetsboard.R` only at start or on Refresh
(#473), so that file is in place before the take, though the terminal
shows Claude writing it after `_targets.R`.

## Files
- `src/`: the pipeline (`_targets.R`, `functions.R`, `report.qmd`), the gt preview
  method (`_targetsboard.R`, until #472), and `make_db.R`, which writes
  `data/churn.duckdb`.
- `record.R`: makes the project in `C:/Users/Public/churn` (the board
  shows its path), drives the board with main's `demo/driver.R`, and
  logs the events. It writes `_targets.R` target by target, then
  `report.qmd` and its `tar_quarto()` target. Each preview's full-screen
  click is retried until it takes (the report's button is below the pane).
- `assemble.py`: the terminal, the board framed, the whooshes and pops,
  the end card. Then the GIF, with `demo/gif.py`'s ffmpeg settings at 10 fps.
- `lens.py`: after `assemble.py`, a lens in the middle that magnifies the
  prompt while it is typed, fading out when it is submitted. Only those
  first 3.6 s change: `python lens.py <in.gif or take.mp4> <out.gif or out.mp4> <ffmpeg>`.

## Rebuilding
Needs main's `demo/` (for `driver.R` and `v3/assemble.py`), targetsboard
installed from main, and tidymodels, ranger, xgboost, duckdb, gt,
tarchetypes, quarto and shinytest2, with the Quarto CLI on `PATH`. From a
checkout of main:

```sh
export DEMO_DIR=demo DEMO_OUT=<build> PITCH_SRC=<this folder>/src NOT_CRAN=true
Rscript <this folder>/record.R
python <this folder>/assemble.py <build> demo <build>/pitch-raw.gif
python <this folder>/lens.py <build>/pitch-raw.gif <build>/pitch.gif <ffmpeg>
python <this folder>/lens.py <build>/take.mp4 <build>/pitch.mp4 <ffmpeg>
```
