# Narration: "Your first targets pipeline"

One clip per numbered line, saved in this folder as 01.m4a, 02.m4a, ...
(any of .wav, .m4a, .mp3 works; a phone's voice recorder is fine).

- Quiet room, phone or mic about a hand's width away, same spot for every clip.
- Half a second of silence before and after each line.
- Read it like you're showing a friend, not presenting. Rewording is fine.
- A retake just replaces the file. Each clip's length sets its beat's length.

01 (about 8 s): over the title, then the empty board
I've never used targets, the R package for pipelines. So I'll ask Claude to build
one, with targetsboard open on the right, and we'll watch it take shape.

02 (about 20 s): Claude writes the script; the board draws it
I ask which airlines and months have the worst delays in the nycflights13 data,
and whether the weather plays a part. Claude writes the functions, then the
pipeline. The moment the script exists, the board draws it. Each box is a target:
one step of the analysis. Nothing has run yet.

03 (about 15 s): the first run; a value
Now we run it. The targets build in order, and the board follows along. About ten
seconds, and it's all up to date. Double-click any target to see its value: here,
the airlines ranked by delay.

04 (about 15 s): a small change; only the heatmap reruns
I ask Claude to hide the small groups in the heatmap. It changes one function.
Only the heatmap goes out of date, and only the heatmap rebuilds. The other nine
are skipped: their results are already saved.

05 (about 15 s): my own edit breaks it
My turn. I add a median to the summary, by hand, and press Run all. And it goes
red. The board shows which target failed, and why: object dep_dealy not found.

06 (about 15 s): Claude finds the typo and fixes it
I ask Claude what I broke. It reads the same error: a typo, "dealy" instead of
"delay". It fixes it and runs again. Five targets rebuild. The data and the
weather model stay cached.

07 (about 18 s): a Quarto report and slides join the pipeline
Time to share it. I ask for a Quarto report and a short slide deck, built by the
pipeline. They join the graph as targets, with arrows from the results they read.
So when a result changes, the report knows it's out of date.

08 (about 18 s): "what will rerun?", then seven rebuild, five don't
One last change: the share of flights more than thirty minutes late. Before
running, I ask what will rerun. Seven of the twelve, and the board says why for
each one. Run all: seven rebuild, and five never run again. That's the time
targets saves you.

09 (about 8 s): the end card
That's targets and targetsboard. Install it, add the Claude plugin, and try it on
your own pipeline.
