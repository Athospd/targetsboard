# An renv project's library reaches every process the board starts (#642):
# the board, its poller, tar_board_state()'s read of the script and a run.
# callr's default carries it: `libpath = .libPaths()`, set in each child
# after its profile, so the calling session's libraries win.

test_that("an renv project's library reaches the board, its poller, tar_board_state() and a run (#642)", {
  skip_on_cran()
  skip_if_not_installed("renv")
  skip_if_not_installed("chromote")
  skip_if(is.null(chromote::find_chrome()), "Chrome not found")
  dir <- withr::local_tempdir()
  # A package at 1.0.0 outside the project, 2.0.0 in its renv library: a
  # process that lost renv's library would find 1.0.0.
  install_probe <- function(version, lib) {
    src <- file.path(dir, paste0("src-", version), "tbprobe")
    dir.create(src, recursive = TRUE)
    writeLines(c(
      "Package: tbprobe", paste("Version:", version), "Title: A Probe", "Description: A probe.",
      "License: MIT", "Authors@R: person('A', 'B', role = c('aut', 'cre'), email = 'a@b.c')"
    ), file.path(src, "DESCRIPTION"))
    writeLines("", file.path(src, "NAMESPACE"))
    dir.create(lib, showWarnings = FALSE, recursive = TRUE)
    status <- system2(file.path(R.home("bin"), "R"), c("CMD", "INSTALL", "--no-test-load", "-l", shQuote(lib), shQuote(src)),
                      stdout = FALSE, stderr = FALSE)
    expect_equal(status, 0)
  }
  outside <- file.path(dir, "outside")
  install_probe("1.0.0", outside)
  project <- file.path(dir, "project")
  dir.create(project)
  # renv's own state in the test's folder, not the user's; no sandbox, and
  # no "out of sync" check: the board's packages come from outside the
  # project (external.libraries), so nothing downloads.
  env <- c(callr::rcmd_safe_env(), RENV_PATHS_ROOT = file.path(dir, "renv-root"),
           RENV_CONFIG_SANDBOX_ENABLED = "FALSE", RENV_CONFIG_SYNCHRONIZED_CHECK = "FALSE")
  external <- c(outside, setdiff(.libPaths(), .Library))
  library <- callr::r(function(project, external) {
    renv::init(project, bare = TRUE, load = FALSE, restart = FALSE)
    renv::settings$external.libraries(external, project = project)
    renv::paths$library(project = project)
  }, args = list(project = project, external = external), env = env)
  install_probe("2.0.0", library)
  writeLines(c(
    "library(targets)",
    # Each process that reads the script says which libraries it has.
    "dir.create('libs', showWarnings = FALSE)",
    "writeLines(.libPaths(), file.path('libs', paste0(Sys.getpid(), '.txt')))",
    "list(tar_target(version, as.character(packageVersion('tbprobe'))))"
  ), file.path(project, "_targets.R"))

  # As an author would: Rscript in the project folder, so its .Rprofile
  # activates renv. (Not callr: it sets the child's libraries after the
  # profile, which is also how every process the board starts keeps the
  # author's session's libraries, renv's.)
  writeLines(c(
    "files <- function() list.files('libs', full.names = TRUE)",
    "board <- targetsboard::tar_board(port = targets::tar_random_port(), browse = FALSE, verbose = FALSE)",
    "before <- length(files())",
    "# A page open: the board's poller reads the script.",
    "b <- chromote::ChromoteSession$new()",
    "b$Page$navigate(attr(board, 'url'))",
    "for (i in 1:120) if (length(files()) > before) break else Sys.sleep(0.5)",
    "from_board <- length(files()) > before",
    "b$close()",
    "board$kill()",
    "invisible(targetsboard::tar_board_state())",
    "run <- targetsboard:::start_run('_targets.R')",
    "run$wait(120 * 1000)",
    # Printed for the failure message: which libraries, and what the run said.
    "print(.libPaths()); print(Sys.getenv('RENV_PROJECT'))",
    "try(print(as.data.frame(targets::tar_meta(fields = c('error', 'warnings')))))",
    "saveRDS(list(library = .libPaths()[1], from_board = from_board,",
    "             libs = lapply(files(), readLines), version = targets::tar_read(version)), 'seen.rds')"
  ), file.path(project, "author.R"))
  # An author's session has no R_CMD and no R_PROFILE_USER. R CMD check
  # leaves them to its children, and renv's activate.R then stays off.
  renv_env <- env[c("RENV_PATHS_ROOT", "RENV_CONFIG_SANDBOX_ENABLED", "RENV_CONFIG_SYNCHRONIZED_CHECK")]
  output <- withr::with_envvar(c(renv_env, R_CMD = NA, R_PROFILE_USER = NA), {
    withr::with_dir(project, suppressWarnings(system2(file.path(R.home("bin"), "Rscript"), "author.R", stdout = TRUE, stderr = TRUE)))
  })
  seen_file <- file.path(project, "seen.rds")
  # The script's own output says why, when it didn't get to the end.
  if (!file.exists(seen_file)) fail(paste(c("author.R failed:", utils::tail(output, 40)), collapse = "
"))
  seen <- readRDS(seen_file)

  expect_equal(normalizePath(seen$library), normalizePath(library))
  expect_true(seen$from_board)
  # The script read by tar_board()'s first draw, the poller, tar_board_state()
  # and the run: renv's library first in each.
  expect_gte(length(seen$libs), 4)
  for (libs in seen$libs) expect_equal(normalizePath(libs[1]), normalizePath(library))
  expect_identical(seen$version, "2.0.0")
})
