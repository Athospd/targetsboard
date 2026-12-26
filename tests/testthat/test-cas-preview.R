# A tar_repository_cas() target gets what a cloud value gets (#674): its file
# is never downloaded over the project's, a failed read says why, reading
# that may download asks first, and Settings shows a short name. No cloud
# account needed: a CAS in a folder (tar_repository_cas_local()), and one
# whose download fails.

skip_if_no_cas_local <- function() {
  skip_if_not("tar_repository_cas_local" %in% getNamespaceExports("targets"), "targets has no tar_repository_cas_local()")
}

# A file target and a value in a local CAS, built; the file edited since.
local_cas_store <- function(.env = parent.frame()) {
  local_pipeline(.env = .env)
  writeLines(c(
    "library(targets)",
    "list(",
    "  tar_target(f, {writeLines('from pipeline', 'out.txt'); 'out.txt'}, format = 'file', repository = tar_repository_cas_local('cas')),",
    "  tar_target(v, 1:3, repository = tar_repository_cas_local('cas'))",
    ")"
  ), "_targets.R")
  targets::tar_make(reporter = "silent")
  writeLines("EDITED BY THE USER", "out.txt")
}

# A value in a CAS whose download fails once the file `fail` exists, as with
# an expired token.
local_failing_cas_store <- function(.env = parent.frame()) {
  local_pipeline(.env = .env)
  writeLines(c(
    "library(targets)",
    "cas <- tar_repository_cas(",
    "  upload = function(key, path) {dir.create('cas', showWarnings = FALSE); file.copy(path, file.path('cas', key))},",
    "  download = function(key, path) if (file.exists('fail')) stop('token expired') else file.copy(file.path('cas', key), path, overwrite = TRUE),",
    "  exists = function(key) file.exists(file.path('cas', key))",
    ")",
    "list(tar_target(v, 1:3, repository = cas))"
  ), "_targets.R")
  targets::tar_make(reporter = "silent")
  file.create("fail")
}

test_that("a repository has a short name, and a CAS in a folder is told from any other", {
  skip_on_cran()
  skip_if_no_cas_local()
  local_cas_store()
  meta <- targets::tar_meta(fields = "repository", targets_only = TRUE)
  encoded <- meta$repository[meta$name == "v"]
  expect_gt(nchar(encoded), 200)
  expect_equal(repository_name(encoded), "CAS (local)")
  expect_true(is_cas_repository(encoded))
  expect_true(is_local_cas(encoded))
  expect_equal(repository_name("aws"), "aws")
  expect_equal(repository_name(c("local", NA)), c("local", NA))
  expect_false(is_cas_repository("aws"))

  # One written by hand can do anything: it is asked about.
  local_failing_cas_store()
  other <- targets::tar_meta(fields = "repository", targets_only = TRUE)$repository
  expect_true(is_cas_repository(other))
  expect_false(is_local_cas(other))
  expect_equal(repository_name(other), "custom (CAS)")
  expect_false(is_local_cas("repository_cas&upload=%%%"))
})

test_that("reading a file target of a repository never writes its files into the project", {
  skip_on_cran()
  skip_if_no_cas_local()
  local_cas_store()
  withr::local_envvar(TAR_ASK = "false")
  expect_true(preview_writes_files(preview_target("f", "_targets")))
  expect_false(preview_writes_files(preview_target("v", "_targets")))
  expect_error(read_preview_value(preview_target("f", "_targets"), "_targets"), "over the project's")
  expect_equal(readLines("out.txt"), "EDITED BY THE USER")
  # Any repository but local: a bucket's file is downloaded over its path too.
  expect_error(read_preview_value(list(name = "f", format = "file", repository = "aws"), "_targets"), "over the project's")
  expect_error(read_preview_value(list(name = "f", format = "file_fast", repository = "gcp"), "_targets"), "over the project's")
  expect_false(preview_writes_files(list(name = "f", format = "file", repository = NULL)))
})

test_that("the preview doesn't read a CAS file target, trusted or not", {
  skip_on_cran()
  skip_if_no_cas_local()
  local_cas_store()
  for (ask in c("false", NA)) {
    withr::local_envvar(TAR_ASK = ask)
    server <- local_app_server()
    shiny::testServer(server, {
      backend_of(server)$stop_poller()
      session$setInputs(`board-graph-flow_focused_node` = "f", `board-graph-flow_double_clicked_node` = "f")
      html <- output[["board-preview-content"]]$html
      expect_match(html, "targets::tar_read(f)", fixed = TRUE)
      expect_match(html, "so the preview doesn", fixed = TRUE)
      expect_match(html, "out.txt", fixed = TRUE)
      # Nothing to trust or to read: no question, no button, no encoded string.
      expect_no_match(html, "Trust this store", fixed = TRUE)
      expect_no_match(html, "Download and preview", fixed = TRUE)
      expect_no_match(html, "repository_cas&", fixed = TRUE)
    })
    expect_equal(readLines("out.txt"), "EDITED BY THE USER")
  }
})

test_that("a value in a CAS in a folder asks for trust only, and is read once trusted", {
  skip_on_cran()
  skip_if_no_cas_local()
  local_cas_store()
  withr::local_envvar(TAR_ASK = NA)
  server <- local_app_server()
  shiny::testServer(server, {
    backend_of(server)$stop_poller()
    session$setInputs(`board-graph-flow_focused_node` = "v", `board-graph-flow_double_clicked_node` = "v")
    html <- output[["board-preview-content"]]$html
    expect_match(html, "Trust this store and read", fixed = TRUE)
    expect_no_match(html, "download", ignore.case = TRUE)
    session$setInputs(`board-preview-trust` = 1)
    html <- output[["board-preview-content"]]$html
    expect_no_match(html, "Trust this store", fixed = TRUE)
    expect_no_match(html, "Download and preview", fixed = TRUE)
    expect_match(html, "3 unique", fixed = TRUE)
  })
})

test_that("a CAS that may be remote asks before it downloads, and says why a download fails", {
  skip_on_cran()
  local_failing_cas_store()
  # TAR_ASK "false": no trust question, the download one.
  withr::local_envvar(TAR_ASK = "false")
  server <- local_app_server()
  shiny::testServer(server, {
    backend_of(server)$stop_poller()
    session$setInputs(`board-graph-flow_focused_node` = "v", `board-graph-flow_double_clicked_node` = "v")
    html <- output[["board-preview-content"]]$html
    expect_match(html, "Download and preview", fixed = TRUE)
    expect_match(html, "may download", fixed = TRUE)
    expect_match(html, "custom (CAS)", fixed = TRUE)
    expect_no_match(html, "repository_cas&", fixed = TRUE)
    session$setInputs(`board-preview-read` = 1)
    html <- output[["board-preview-content"]]$html
    expect_match(html, "token expired", fixed = TRUE)
    expect_match(html, "Couldn't download the value from custom (CAS)", fixed = TRUE)
    expect_no_match(html, "No value stored", fixed = TRUE)
  })
})

test_that("the trust question of a CAS that may be remote also says it may download, and its answer goes ahead", {
  skip_on_cran()
  local_failing_cas_store()
  withr::local_envvar(TAR_ASK = NA)
  server <- local_app_server()
  shiny::testServer(server, {
    backend_of(server)$stop_poller()
    session$setInputs(`board-graph-flow_focused_node` = "v", `board-graph-flow_double_clicked_node` = "v")
    html <- output[["board-preview-content"]]$html
    expect_match(html, "Trust this store and read", fixed = TRUE)
    expect_match(html, "may download", fixed = TRUE)
    expect_no_match(html, "Download and preview", fixed = TRUE) # one card, not two
    session$setInputs(`board-preview-trust` = 1)
    html <- output[["board-preview-content"]]$html
    expect_no_match(html, "Download and preview", fixed = TRUE)
    expect_match(html, "token expired", fixed = TRUE)
    expect_no_match(html, "No value stored", fixed = TRUE)
  })
})

test_that("Settings and search show a repository by its short name", {
  skip_on_cran()
  local_failing_cas_store()
  encoded <- targets::tar_meta(fields = "repository", targets_only = TRUE)$repository
  html <- as.character(settings_ui(data.frame(name = "v", repository = encoded)))
  expect_match(html, "custom (CAS)", fixed = TRUE)
  expect_no_match(html, "repository_cas&", fixed = TRUE)
  index <- search_index(
    data.frame(id = c("v", "w")),
    meta = data.frame(name = c("v", "w"), type = "stem", format = "rds", repository = c(encoded, "aws"))
  )
  hits <- index[index$field == "repository", ]
  expect_equal(hits$text[hits$name == "v"], "custom (CAS)")
  expect_equal(hits$text[hits$name == "w"], "aws")
})

test_that("a branch's inputs are not read when that downloads, or writes files into the project", {
  inputs <- function(format, repository) {
    list(list(input = "x", type = "stem", index = 1L, n = 2L, bytes = 10, format = format, repository = repository))
  }
  read <- function(code) "THE VALUE"
  shown <- function(format, repository) as.character(branch_inputs_ui(inputs(format, repository), read = read))
  # A value in a local folder is read; the slice's code shows either way.
  expect_match(shown("rds", "local"), "THE VALUE", fixed = TRUE)
  expect_no_match(shown("rds", "aws"), "THE VALUE", fixed = TRUE)
  expect_match(shown("rds", "aws"), "Not read: it may download", fixed = TRUE)
  expect_match(shown("rds", "repository_cas&upload=a&download=b&exists=c"), "Not read: it may download", fixed = TRUE)
  expect_match(shown("file", "local"), "THE VALUE", fixed = TRUE) # a local file target keeps its files where they are
  expect_no_match(shown("file", "gcp"), "THE VALUE", fixed = TRUE)
  expect_match(shown("file", "gcp"), "write its files over the project's", fixed = TRUE)
})

# A file pattern in a local CAS, then the repository changed to `local` in a
# run whose second branch failed: its records disagree. Edited since.
local_mixed_store <- function(first, then, .env = parent.frame()) {
  local_pipeline(.env = .env)
  script <- function(repository, fails) {
    writeLines(c(
      "library(targets)",
      "tar_option_set(error = 'continue')",
      "list(",
      "  tar_target(i, 1:2),",
      "  tar_target(fs, {",
      sprintf("    if (%s && i == 2) stop('bad')", fails),
      "    p <- paste0('out', i, '.txt'); writeLines(paste('pipeline', i), p); p",
      sprintf("  }, pattern = map(i), format = 'file', repository = %s),", repository),
      "  tar_target(use, readLines(fs), pattern = map(fs))",
      ")"
    ), "_targets.R")
    try(suppressWarnings(targets::tar_make(reporter = "silent")), silent = TRUE)
  }
  script(first, "FALSE")
  if (!is.null(then)) script(then, "TRUE")
  for (file in c("out1.txt", "out2.txt")) writeLines("EDITED BY THE USER", file)
}
in_cas <- "tar_repository_cas_local('cas')"
expect_edits_kept <- function() {
  for (file in c("out1.txt", "out2.txt")) expect_equal(readLines(file), "EDITED BY THE USER")
}

test_that("a pattern of CAS files is never read: one branch, or all combined", {
  skip_on_cran()
  skip_if_no_cas_local()
  local_mixed_store(in_cas, NULL)
  withr::local_envvar(TAR_ASK = "false")
  for (branch in 0:2) {
    target <- preview_target("fs", "_targets", branch = branch)
    expect_error(read_preview_value(target, "_targets"), class = "tb_writes_files")
  }
  # The card names that branch's file and reads that branch; all of them, all.
  one <- as.character(preview_gate(preview_target("fs", "_targets", branch = 2L)))
  expect_match(one, "<code>out2.txt</code>", fixed = TRUE)
  expect_match(one, "<code>targets::tar_read(fs, branches = 2)</code>", fixed = TRUE)
  all <- as.character(preview_gate(preview_target("fs", "_targets", branch = 0L)))
  expect_match(all, "<code>out1.txt, out2.txt</code>", fixed = TRUE)
  expect_match(all, "<code>targets::tar_read(fs)</code>", fixed = TRUE)
  expect_edits_kept()
})

test_that("branches left in a CAS keep all branches combined from being read, whatever the pattern's record says", {
  skip_on_cran()
  skip_if_no_cas_local()
  # The pattern's record says "local"; its first branch's says CAS.
  local_mixed_store("'local'", in_cas)
  withr::local_envvar(TAR_ASK = "false")
  expect_error(read_preview_value(preview_target("fs", "_targets", branch = 0L), "_targets"), class = "tb_writes_files")
  expect_error(read_preview_value(preview_target("fs", "_targets", branch = 1L), "_targets"), class = "tb_writes_files")
  expect_edits_kept()
  # The other way around: a branch built again in "local" reads as any.
  local_mixed_store(in_cas, "'local'")
  expect_error(read_preview_value(preview_target("fs", "_targets", branch = 0L), "_targets"), class = "tb_writes_files")
  expect_equal(unname(read_preview_value(preview_target("fs", "_targets", branch = 1L), "_targets")), "out1.txt")
  expect_edits_kept()
})

test_that("in the board, a CAS file stays as edited through trust, its branches, a branch's inputs and a cell's dialog", {
  skip_on_cran()
  skip_if_no_cas_local()
  local_mixed_store(in_cas, NULL)
  branch <- targets::tar_branches(use)$use[[1]]
  for (ask in c("false", NA)) {
    withr::local_envvar(TAR_ASK = ask)
    server <- local_app_server()
    shiny::testServer(server, {
      backend_of(server)$stop_poller()
      session$setInputs(`board-graph-flow_focused_node` = "fs", `board-graph-flow_double_clicked_node` = "fs")
      for (picked in 0:2) {
        session$setInputs(`board-preview-branch` = picked)
        expect_match(output[["board-preview-content"]]$html, "so the preview doesn", fixed = TRUE)
      }
      # Asked for anyway: the read, and a cell of the value.
      session$setInputs(`board-preview-trust` = 1, `board-preview-read` = 1)
      session$setInputs(`board-preview-cell_open` = list(row = 1, column = "x"))
      expect_match(output[["board-preview-content"]]$html, "so the preview doesn", fixed = TRUE)
      session$setInputs(`board-graph-flow_focused_node` = "use")
      session$setInputs(`board-preview-inputs_open` = branch)
      html <- output[["board-preview-inputs"]]$html
      expect_match(html, "write its files over the project", fixed = TRUE)
      expect_match(html, "targets::tar_read(fs, branches = 1)", fixed = TRUE)
    })
    expect_edits_kept()
  }
})

test_that("Profile doesn't run a target whose inputs would be written over the project's", {
  meta <- data.frame(
    name = c("f", "fs", "fs_1", "v", "local_f"), type = c("stem", "pattern", "branch", "stem", "stem"),
    parent = c(NA, NA, "fs", NA, NA), format = c("file", "file", "file", "rds", "file"),
    repository = c("repository_cas&upload=a", "local", "aws", "aws", "local")
  )
  expect_equal(inputs_writing_files(meta, c("f", "fs", "v", "local_f")), c("f", "fs"))
  expect_length(inputs_writing_files(meta, c("v", "local_f")), 0)
  expect_length(inputs_writing_files(NULL, "f"), 0)

  withr::local_options(targetsboard.profile = TRUE)
  skip_if_not_installed("profvis")
  started <- 0
  start <- function(...) { started <<- started + 1; stop("started") }
  target <- list(name = "y", code = "profvis::profvis({})", seconds = 1, dir = ".")
  shiny::testServer(profile_server, args = list(target = shiny::reactive(c(target, list(overwrites = "f"))), start = start), {
    expect_match(output$block$html, "loading its input f would write its files over the project", fixed = TRUE)
    expect_no_match(output$block$html, "<button[^>]*-profile\"")
    session$setInputs(profile = 1)
    session$setInputs(confirm = 1)
  })
  expect_equal(started, 0)
})

test_that("a CAS target never built, a local one and a tar_format() one are as before", {
  skip_on_cran()
  skip_if_no_cas_local()
  local_cas_store()
  lines <- readLines("_targets.R")
  writeLines(c(lines[-length(lines)], ",", "  tar_target(new, 1, format = 'file', repository = tar_repository_cas_local('cas')),",
               "  tar_target(plain, 41)", ")"), "_targets.R")
  targets::tar_make(names = "plain", reporter = "silent")
  withr::local_envvar(TAR_ASK = NA)
  expect_null(preview_target("new", "_targets"))
  server <- local_app_server()
  shiny::testServer(server, {
    backend_of(server)$stop_poller()
    session$setInputs(`board-graph-flow_focused_node` = "new", `board-graph-flow_double_clicked_node` = "new")
    expect_match(output[["board-preview-content"]]$html, "No value stored for this target yet.", fixed = TRUE)
    session$setInputs(`board-graph-flow_focused_node` = "plain")
    html <- output[["board-preview-content"]]$html
    expect_match(html, "41", fixed = TRUE)
    expect_no_match(html, "Trust this store|Download and preview")
  })
  expect_equal(readLines("out.txt"), "EDITED BY THE USER")
  # tar_format()'s trust question says nothing of downloads.
  custom <- as.character(trust_gate(list(name = "a", format = "format_custom&read=x", repository = "local", custom_code = TRUE)))
  expect_match(custom, "Trust this store and read", fixed = TRUE)
  expect_no_match(custom, "download", ignore.case = TRUE)
})

test_that("the cards of aws and gcp values say what they said", {
  value <- as.character(preview_gate(list(name = "v", format = "rds", bytes = 2048, repository = "aws")))
  expect_match(value, "This value is stored in the cloud \\(aws\\), .*: reading it downloads it, which your provider may bill, and needs its R package and your credentials\\. It goes to a temporary file, never into the project\\.")
  file <- gsub("\\s+", " ", as.character(preview_gate(list(name = "f", format = "file", paths = "a.csv", repository = "gcp"))))
  expect_match(file, "This file is stored in the cloud (gcp): downloading it writes it over <code>a.csv</code> in the project", fixed = TRUE)
  expect_match(file, "in the console downloads it there.", fixed = TRUE)
})

test_that("a CAS value whose format's package is missing still says which to install (#228)", {
  skip_on_cran()
  local_failing_cas_store()
  withr::local_envvar(TAR_ASK = "false")
  local_mocked_bindings(missing_format_package = function(format) "This target is stored as x: install the x package to preview it.")
  server <- local_app_server()
  shiny::testServer(server, {
    backend_of(server)$stop_poller()
    session$setInputs(`board-graph-flow_focused_node` = "v", `board-graph-flow_double_clicked_node` = "v")
    session$setInputs(`board-preview-read` = 1)
    html <- output[["board-preview-content"]]$html
    expect_match(html, "install the x package", fixed = TRUE)
    expect_no_match(html, "Couldn't download", fixed = TRUE)
  })
})

test_that("trusting a store doesn't skip the question of a value too large to read on its own", {
  skip_on_cran()
  local_failing_cas_store()
  withr::local_envvar(TAR_ASK = NA)
  local_mocked_bindings(preview_bytes_limit = function() 1)
  server <- local_app_server()
  shiny::testServer(server, {
    backend_of(server)$stop_poller()
    session$setInputs(`board-graph-flow_focused_node` = "v", `board-graph-flow_double_clicked_node` = "v")
    html <- output[["board-preview-content"]]$html
    expect_match(html, "Trust this store and read", fixed = TRUE)
    expect_no_match(html, "goes ahead", fixed = TRUE)
    session$setInputs(`board-preview-trust` = 1)
    html <- output[["board-preview-content"]]$html
    expect_match(html, "Download and preview", fixed = TRUE)
    expect_match(html, "the preview reads on its own", fixed = TRUE)
    expect_no_match(html, "token expired", fixed = TRUE)
  })
})

test_that("all branches combined keep the pattern's format when its first branch is a NULL stand-in", {
  skip_on_cran()
  skip_if_no_cas_local()
  local_pipeline()
  writeLines(c(
    "library(targets)",
    "tar_option_set(error = 'null', repository = tar_repository_cas_local('cas'))",
    "list(tar_target(i, 1:3), tar_target(p, if (i == 1) stop('bad') else i, pattern = map(i)))"
  ), "_targets.R")
  suppressWarnings(targets::tar_make(reporter = "silent"))
  all <- preview_target("p", "_targets", branch = 0L)
  expect_equal(all$pattern$stand_ins, 1)
  expect_equal(all$format, "rds")
  expect_true(is_local_cas(all$repository))
})

test_that("a CAS is local only when each function is one call to targets' own", {
  encode <- function(download) {
    code <- c(upload = "targets::tar_cas_u('cas', key, path)", download = download, exists = "targets::tar_cas_e('cas', key)")
    url_safe <- function(x) gsub("=+$", "", chartr("+/", "-_", gsub("\n", "", jsonlite::base64_enc(charToRaw(x)))))
    paste0("repository_cas&", paste(names(code), vapply(code, url_safe, ""), sep = "=", collapse = "&"))
  }
  expect_true(is_local_cas(encode("targets::tar_cas_d('cas', key, path)")))
  expect_false(is_local_cas(encode("targets::tar_cas_d('cas', key, path); remote::get(key)")))
  expect_false(is_local_cas(encode("targets::tar_cas_d('cas', key, path) || remote::get(key)")))
  expect_false(is_local_cas(encode("targets::tar_cas_d('cas', key, remote::get(key))")))
  expect_false(is_local_cas(encode("remote::tar_cas_d('cas', key, path)")))
  expect_false(is_local_cas(encode("targets::tar_cas_d('cas', key")))
})
