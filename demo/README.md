# The demo videos

Real recordings of the board, in headless Chrome, on an air-quality
pipeline. Each take has its own folder and builds its own video:

| Take | Video | What it is |
|---|---|---|
| `v1/` | `targetsboard-demo-v1.mp4` | the first 2.5-minute walkthrough, with a title card |
| `v2/` | `targetsboard-demo-v2.mp4` | faster, on DAG control, values and debugging; camera moves and chapter cards drawn in post |
| `v3/` | `targetsboard-demo-v3.mp4` | v2's path with the waits cut out, zooms framed on what they show, the fix in three steps, and a jazz soundtrack; linked from the package README |
| `v4/` | `targetsboard-demo-v4.mp4`, `targetsboard-demo-v4-vertical.mp4` | a ~100-second pitch, "See it. Understand it. Fix it. Without rerunning what's already done.": a fast hook (run, fail, fix, rerun one), five chapters on a 21-target pipeline, the Pulse-brand cards and thumbnail; plus a 30-second vertical cut for social media (#179) |
| `v5/` | `targetsboard-demo-v5.mp4` | "Your first targets pipeline", a ~3-minute tutorial for first-timers: a real Claude Code session, replayed beside the board on nycflights13, from an empty board to a Quarto report and slides, with the terminal, the editor and the board side by side, in Nord dark |
| `readme/` | `build/readme.gif` | the README's GIF, also the site's home page: an error found, fixed and rebuilt, nothing else rerunning; take four's pipeline and fix in Nord dark, 20 s at 960 px, about 2.5 MB; published to the `media` branch at `demo/readme-demo.gif` (#438) |
| `articles/get-started/` | `build/get-started.gif` | the "Get started" article's GIF: a run turns the airquality example green, then a double-click shows a plot; published to `media` at `demo/articles/get-started.gif` (#434). Every GIF take: `python demo/gif.py <folder>`, with `gif-take.R` for what takes share |
| `articles/when-a-target-fails/` | `build/when-a-target-fails.gif` | "When a target fails"'s GIF: the airquality example with `forecast` broken, its Problems row, error and traceback, and its Reproduce code copied; recorded in a folder that names no user, so Debug shows; on `media` at `demo/articles/when-a-target-fails.gif` (#434) |
| `articles/running/` | `build/running.gif` | "Running your pipeline"'s GIF: `plot_trend()` changed, a pane says why, two of its three plots selected and run, the third stays outdated; on `media` at `demo/articles/running.gif` (#434) |
| `articles/looking-at-values/` | `build/looking-at-values.gif` | "Looking at values"'s GIF: a data frame's Rows and Columns, then a plot; on `media` at `demo/articles/looking-at-values.gif` (#434) |
| `articles/scripts-and-projects/` | `build/scripts-and-projects.gif` | "Scripts, projects and your editor"'s GIF: the Project field switches to a second project, then the Script tab; recorded in a folder that names no user; on `media` at `demo/articles/scripts-and-projects.gif` (#434) |
| `articles/large-graph/` | `build/large-graph.gif` | "Finding your way in a large graph"'s GIF: a search lights up the targets that warned; on `media` at `demo/articles/large-graph.gif` (#434) |
| `articles/large-graph-fold/` | `build/large-graph-fold.gif` | the same article's second GIF: three `tar_map()` families, two folded at once from a selection's toolbar, Tidy closing the gaps, then unfolded from the menu and Tidied again; on `media` at `demo/articles/large-graph-fold.gif` (#661, #662) |
| `articles/sharing/` | `build/sharing.png` | "Sharing a board"'s still: the airquality example exported with `tar_board_export()`, opened in a browser on `ozone_plot`; `Rscript demo/articles/sharing/record.R`; on `media` at `demo/articles/sharing.png` (#434) |
| `articles/reproduce-and-debug/` | `build/reproduce-and-debug.gif` | "Reproduce and debug a target"'s GIF: the airquality example's `clean` warned with no traceback; Stop at warnings on, `clean` invalidated and run again, red with a traceback, then its Debug run code; recorded in a folder that names no user; on `media` at `demo/articles/reproduce-and-debug.gif` (#434) |
| `articles/patterns-and-branches/` | `build/patterns-and-branches.gif` | "Patterns and branches"'s GIF: the airquality example with `fit_month()` failing on September; `ozone_model`'s branches unfolded, the failing one's error and slice, then August's value alone; recorded in a folder that names no user; on `media` at `demo/articles/patterns-and-branches.gif` (#434) |
| `articles/why-it-reruns/` | `build/why-it-reruns.gif` | "Why a target reruns, or doesn't"'s GIF: the airquality example with `raw` as a `tar_age()` target and `plot_ozone()` changed; an up-to-date target's reason, `raw`'s rule and when it is due, then `ozone_plot`'s changed function and its code; on `media` at `demo/articles/why-it-reruns.gif` (#434) |
| `articles/profile-a-slow-target/` | `build/profile-a-slow-target.gif` | "Profile a slow target"'s GIF: the airquality example; the legend's Times on, then `model` profiled from its Debug section and its flame graph linked; recorded in a folder that names no user; needs profvis; on `media` at `demo/articles/profile-a-slow-target.gif` (#434) |
| `stan-demo/` | `build/stan-demo.gif` | the stantargets showcase: the eight schools example (`targets_stan_demo.R`) with a typo in the non-centred model, shown in the Problems tab, fixed, refreshed and rebuilt, the centred fit left alone; then the fit's summary and the tau plot. Needs `STAN_LIB` (a library with cmdstanr, stantargets, posterior) and `CMDSTAN`; published to the `media` branch at `demo/stan-demo.gif` (#452) |
| `judicial/` | `build/judicial.gif` | the court-data showcase: the judicial example (`targets_judicial.R`) from an empty store; Run all fills a branch per process, one download times out and its branch is red under its CNJ number; then a decision's PDF, its chunks, Glimpse in the database on `trechos`, and the searches by meaning and by words. Fictitious decisions; recorded in a folder that names no user; set `QUARTO_R` if Quarto doesn't find R; published to the `media` branch at `demo/judicial.gif` (#522) |
| `projects/` | `targetsboard-projects.mp4` | a 90-second tutorial on targets projects (`_targets.yaml`), on `dev/projects/`'s sandbox, following its `play.R` |

Take one goes like this:

1. **Watch it run**: Run all, spinners and flowing edges, a pattern's branch
   counts, then the warning and error marks.
2. **Values**: a skimr summary, two ggplots and a gt HTML report in the
   preview.
3. **Your DAG, your way**: drag, Tidy, the right-click menu selecting a
   lineage, and Ctrl-click on a group.
4. **Debugging**: the Problems tab and the Problem pane. Then the script is
   fixed and the errored target alone is rebuilt.
5. **And more**: the Log tab and dark mode.

Each take's soundtrack is synthesized from scratch by its `soundtrack.py`:
no samples, no licences.

## Rebuilding a take

From the package folder, with the package installed (the recordings use the
installed targetsboard):

```sh
R CMD INSTALL .
python demo/v1/make-demo-v1.py              # about 4 minutes
python demo/v1/make-demo-v1.py --no-record  # reuse the frames, redo cards, music and video
```

`v2/make-demo-v2.py`, `v3/make-demo-v3.py`, `v4/make-demo-v4.py` and
`projects/make-demo-projects.py` work the same way. The projects take reuses take three's soundtrack and
assembler, and drives the board with `driver.R`: take three's driving
helpers (cursor, clicks, captions, camera, cuts), plus a console card for R
code and file contents.

It needs:
- **R:** shinytest2, chromote, skimr, ggplot2, broom and gt;
- **Chrome;**
- **Python:** numpy, pillow and imageio-ffmpeg (which brings its own ffmpeg).

Intermediate files go to each take's `build/`. Neither they nor the videos
are committed: they are on YouTube, v1 at https://youtu.be/z2TOGc4vmFk and
v3 at https://youtu.be/pEsTN9rke2U. The README links to v3 through the
poster `man/figures/README-demo.jpg`, which `v3/make-demo-v3.py` rewrites
too.

To check a take without watching it, make a contact sheet: a frame every 5
seconds of the recording.

```sh
python demo/sheet.py 0 150 5 sheet.png demo/v1/build
```

v2 and v3 can also render single frames of the finished cut:
`python demo/v3/assemble.py demo/v3/build demo/v3/build/end.png - - --stills 5 20 40`.

## Files

Shared by every take, in `demo/`:

| File | Role |
|---|---|
| `pipeline.R` | the demo pipeline, broken or fixed |
| `cards.R`, `cards/` | the title and end cards |
| `common.py` | finding Rscript |
| `sheet.py` | contact sheets, to review a take |

In each take's folder:

| File | Role |
|---|---|
| `make-demo-v*.py` | runs every step |
| `record.R` | the scenes: cursor moves, clicks, captions (v2, v3: also camera moves and cuts, as events) |
| `soundtrack.py` | the music |
| `assemble.py` | frames, cards and music into the video |
| `v1/recorder.R` | the screencast to `build/frames/` |
| `v1/overlay.js` | the cursor, click ripples, captions and code card, drawn over the page |

Take four has its own pipeline (`v4/pipeline.R`, with a second project for
the projects scene), cards (`v4/cards/`, rendered by `v4/cards.R`) and an
assembler on top of take three's (`v4/assemble.py`): it adds the hook, the
tagline card, tooltips drawn in post and the vertical cut. Its
`record.R` marks the hook's stretches with `hook()` and the vertical cut's
with `short()`. Check a cut with
`python demo/v4/assemble.py demo/v4/build - - [--vertical] --stills 5 20`.
