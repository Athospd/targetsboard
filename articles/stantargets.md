# Bayesian pipelines with stantargets

[stantargets](https://docs.ropensci.org/stantargets/) writes the targets
of a Stan model for you: one `tar_stan_mcmc()` call gives the model’s
file, its data, the fit, and the fit’s draws, summary and diagnostics.
The board knows these targets. It draws each call as one family, says
what each target is, and reads the fit’s health from what targets
stored, without running Stan.

This article is for an R user who knows targets but not much Stan.
Stan’s own words are explained where they come up.

![The stan_demo example on the board: one box, tar_stan_mcmc(schools),
around the two models' files, their data, the two fits and each fit's
draws, summary and diagnostics, with tau_plot outside
it](https://raw.githubusercontent.com/Athospd/targetsboard/media/pr-443b/stan-family-stan_demo-light.png)

## Try it

Two example pipelines use stantargets. Both need cmdstanr and
stantargets (neither is on CRAN), posterior, and CmdStan itself:

``` r

install.packages(
  c("cmdstanr", "stantargets"),
  repos = c("https://stan-dev.r-universe.dev", "https://ropensci.r-universe.dev", getOption("repos"))
)
cmdstanr::install_cmdstan()
```

- `stan_demo`: the eight schools model, centred and non-centred, fitted
  in one `tar_stan_mcmc()` call, with a plot of tau from both fits. 12
  targets.
- `stan`: every pattern the board meets with stantargets, including a
  healthy fit (`good`) and an unhealthy one (`bad`, Neal’s funnel).

Copy one into an empty folder, run it, and open the board:

``` r

targetsboard::tar_board_example("stan")
targets::tar_make() # the first run compiles the models: a minute or two
targetsboard::tar_board()
```

## What the board does

### One box per call

Each `tar_stan_*()` call gets a family box, as a `tar_map()` family
does, labelled by the call: `tar_stan_mcmc(good)` around its model file,
data, fit, draws, summary and diagnostics. The box comes from the
targets’ commands, so a call in Target Markdown counts too. Folded, a
call is one node per Stan model, beside the data its models share.

### What each target is

Each target gets an icon and a line in the Value pane for its role: the
Stan model, its data, a fit, its draws, summary or sampler diagnostics,
and a simulation study’s batches and results. A fit’s line names the
targets to read instead of its CmdStan output files, which a stored fit
doesn’t keep. Other kinds of target are in [Reports and kinds of
target](https://athospd.github.io/targetsboard/articles/reports-and-kinds.md).

### The model file

A model’s `.stan` file previews as Stan code, in colour. Open in editor
on its file target opens it. Change it, and Why outdated says “Its Stan
model, `x.stan`, changed”.

![A .stan file in the Value pane: its data, parameters and model blocks,
coloured as Stan
code](https://raw.githubusercontent.com/Athospd/targetsboard/media/pr-443c/stan-file-preview-light.png)

### Compiling

Stan turns a model into a program before it samples, and that takes a
while. A fit whose last build compiled its model says so: “Includes
compiling the Stan model of good_mcmc_x” in the run summary, and a line
in the fit’s Value pane. It’s a guess, from the model’s program written
while the fit ran: targets doesn’t time compiling apart from sampling.

### The fit’s health

A fit can build without an error and still be wrong: Stan only warns,
and targets doesn’t keep warnings. So the board checks the fit itself,
from the stored targets, against Stan’s fixed thresholds:

| Check | What it means | A problem when |
|----|----|----|
| Divergences | The sampler hit a region it couldn’t follow. | any, after warmup |
| Tree depth | The sampler gave up lengthening a step: an efficiency concern. | it hit the maximum |
| E-BFMI | How well the sampler moves between energy levels. | below 0.3 in a chain |
| R-hat | Whether the chains agree. | above 1.01 |
| ESS | The effective sample size: how many independent draws the chains are worth. | below 100 per chain |

The checks show in three places:

- **The Value pane:** a fit, its summary and its diagnostics get a
  “Stan’s checks” card, with what to try for each problem. Only the
  checks its targets allow are made, and the card names them.
- **The Problems pane:** a fit that fails a check gets a “Stan” row with
  its first problem and the others it failed; a click opens its card.
- **`tar_board_state()$stan`:** a row per check made on each built fit,
  passed or not, for a script or an agent.

### Previews in Stan’s terms

- **A stored fit** shows a card of how it was sampled: method, model,
  chains and iterations, adapt_delta, max_treedepth, seed, Stan version
  and time, read from the fit itself, with no cmdstanr needed.
- **A summary** with R-hat or ESS opens on a Convergence tab, worst
  R-hat first, with the cells past Stan’s thresholds marked.
- **Draws** preview as any table.

## A healthy fit and an unhealthy one

In the `stan` example, `good` is a simple model that samples well. Its
card says what was checked and that nothing failed:

![Stan's checks for good_mcmc_x: no problems in what was checked,
divergences, tree depth, E-BFMI, R-hat and
ESS](https://raw.githubusercontent.com/Athospd/targetsboard/media/pr-443d/stan-health-good-light.png)

`bad` is Neal’s funnel, written the centred way: a shape the sampler
struggles with. It builds, and targets calls it up to date, but every
check fails:

![Stan's checks for bad_mcmc_funnel: 5 problems, divergent transitions,
the maximum tree depth, E-BFMI below 0.3, R-hat above 1.01 and a low
effective sample size, each with what to
try](https://raw.githubusercontent.com/Athospd/targetsboard/media/pr-443d/stan-health-bad-light.png)

The Problems pane lists it beside the targets that errored:

![The Problems pane: bad_mcmc_funnel, a Stan problem, 2 divergent
transitions after warmup, and 4
more](https://raw.githubusercontent.com/Athospd/targetsboard/media/pr-443f/problems-stan-light.png)

The usual fix for a funnel is the non-centred form of the model, which
`stan_demo` compares with the centred one. Break a line of either of its
models, and only that model’s targets rerun:

![The stan_demo example: a line of the non-centred model broken, only
its targets going outdated, its fit failing with Stan's error while the
centred fit stays up to date, then the line fixed and only those targets
rebuilt](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/stan-demo.gif)

## What it doesn’t do

- **Simulation studies’ coverage and SBC** (simulation-based
  calibration): their targets get icons and boxes, but no checks of
  their own yet
  ([\#630](https://github.com/Athospd/targetsboard/issues/630)).
- **cmdstanr used directly** in a plain `tar_target()`: such a fit gets
  the board’s usual treatment, a data frame of summaries previews as any
  table. stantargets is the supported way.
- **brms, rstanarm and rstan fits:** no Stan checks.
- **Live sampling progress:** the board shows a fit running, not its
  iterations.

## Gotchas

- A stored fit has its CSV files removed, so use the draws, summary and
  diagnostics targets, not the fit’s own methods.
- Stan’s warnings don’t reach targets: check the board’s Problems pane.
- Add `rhat = posterior::rhat` to a simulation study’s `summaries` to
  get convergence per rep.
- List every package a target uses (dplyr, SBC) in
  `tar_option_set(packages = )`: workers don’t see your
  [`library()`](https://rdrr.io/r/base/library.html) calls.
- A `.stan` file in a temporary folder reruns forever.
- The compiled program (`x.exe` beside `x.stan`) sits next to the model,
  untracked by targets.
