is_html_file_path <- function(x) {
  any(grepl("[.]html?$", x, ignore.case = TRUE) & file.exists(x))
}

extract_html_file_path <- function(x) {
  x[grepl("[.]html?$", x, ignore.case = TRUE) & file.exists(x)]
}

# Serve the folder of this one report (so a non-self-contained Quarto
# report still finds its _files/ assets) under its own URL prefix, and
# return the URL of the report. A page of a website or book is served from
# its site's root instead, so a page in a subfolder still reaches
# ../site_libs/ and links to the other pages.
serve_html_report <- function(path) {
  path <- normalizePath(path, winslash = "/")
  root <- html_root(path)
  prefix <- paste0("report_", substr(rlang::hash(root), 1, 12))
  shiny::addResourcePath(prefix, root)
  # Its time in the URL: rendered again, the frame loads it fresh, not a
  # cached copy that points to assets Quarto has since renamed (#251).
  version <- format(round(as.numeric(file.mtime(path)) * 1000), scientific = FALSE)
  paste0(prefix, "/", utils::URLencode(substring(path, nchar(root) + 2)), "?v=", version)
}

# The folder a page is served from: the nearest folder above it, at most
# five up, that holds site_libs/ (the root of a Quarto or R Markdown
# website or book), else its own folder.
html_root <- function(path) {
  here <- dirname(path)
  for (i in 1:5) {
    if (dir.exists(file.path(here, "site_libs"))) return(here)
    up <- dirname(here)
    if (identical(up, here)) break
    here <- up
  }
  dirname(path)
}

# An HTML document in a frame, served with its folder. Fullscreen is
# allowed: a revealjs deck goes fullscreen with F.
html_view <- function(path) {
  # In an exported page, the file itself: no board serves it (#284).
  # Its folder's assets are inlined, so the srcdoc is self-contained.
  if (exporting_page()) {
    return(shiny::tags$iframe(class = "tb-preview-document", srcdoc = inline_html_report(path), title = basename(path)))
  }
  shiny::tags$iframe(class = "tb-preview-document", src = serve_html_report(path), title = basename(path), allow = "fullscreen")
}

#' How the board previews a target's value
#'
#' The value preview, opened by a double-click on a target, shows its value
#' in a frame: a header with the target's class, size, format and build time,
#' and one tab per *view* of the value. `tar_board_preview()` gives the views:
#' an S3 generic, so a class gets its own preview with a method.
#'
#' A method returns one view, or a named list of views shown as tabs in that
#' order. A view is HTML (a tag, a tag list or an htmlwidget) or a plot,
#' wrapped in [tar_board_preview_plot()]. `NULL` means no view of its own.
#' The frame always adds a last tab, "Printed", with what `print()` shows,
#' and falls back to it alone when a method errors.
#'
#' @section Files:
#' The value of a file target (`format = "file"`) is its paths. The board
#' shows each file in its own section, 50 at a time, and builds a file's view
#' only when its section opens: `tar_board_preview()` is called with the
#' path, of class `tar_board_file_<extension>` (lower case) and
#' `tar_board_file`. The board's method shows images, PDF and HTML files,
#' CSV and TSV files as tables, Markdown, and the first lines of text files,
#' with R code in colour. A duckdb or SQLite file (`.duckdb`, `.db`,
#' `.sqlite`) lists its tables, with their columns, row counts and first
#' rows: opened read-only, in another process, by the board itself (it needs
#' DBI and duckdb or RSQLite). A `.sql` file shows its connection, with
#' anything like a password masked, and the targets it reads, from
#' sqltargets' header comments. A method for, say, `tar_board_file_parquet`
#' adds a type. A rendered website or book (a folder with an `index.html`, as
#' `tarchetypes::tar_quarto()` returns for a Quarto project) shows its front
#' page, with its links; a Quarto source shows the page it rendered to, from
#' the project's output folder.
#'
#' @section Where methods come from:
#' A package registers its methods as usual, with `S3method()` in its
#' NAMESPACE (roxygen2's `@exportS3Method targetsboard::tar_board_preview`).
#' For a project's own classes, put the methods in a file `_targetsboard.R`
#' in the board's folder, beside `_targets.R`. The board sources that file,
#' and only that file, when it starts and on Refresh, and registers the
#' `tar_board_preview.<class>()` functions it defines. A method there
#' replaces the board's own, or a package's, for the same class, and is
#' dropped when it is removed from the file. The pipeline itself never runs
#' inside the board.
#'
#' @section Glimpsing a database:
#' A stored dbplyr lazy table keeps its query, not its connection. Its
#' Value pane offers "Glimpse in the database" (its first 100 rows) and
#' "Count rows", once `_targetsboard.R` defines how to connect:
#' ```
#' tar_board_connect <- function(target, backend) {
#'   DBI::dbConnect(duckdb::duckdb(), "path/to.duckdb", read_only = TRUE)
#' }
#' ```
#' `target` is the target's name and `backend` its stored connection's
#' class, such as `"duckdb_connection"`; return `NULL` for a target the
#' board shouldn't read. Read credentials as the pipeline does (environment
#' variables, keyring), and connect read-only where you can: the board runs
#' only the stored query, capped, but can't enforce read-only itself. Each
#' glimpse asks first, showing the SQL (every time on a warehouse billed by
#' use; on BigQuery, with its dry run's estimate of the bytes it would
#' process), runs in a background process for up to 30 s
#' (`options(targetsboard.glimpse_timeout)`), and is kept for the session
#' only: never stored, never in an export.
#'
#' A sqltargets `tar_sql()` target gets the same two buttons: they run its
#' `.sql` file's query again, with its params, on the same connection.
#' `backend` is then the class its `-- !preview conn=` line's driver makes
#' (`duckdb::duckdb()` gives `"duckdb_connection"`). Only a `SELECT` or
#' `WITH` query runs, and only glue's `{param}` and `{param*}` are filled.
#'
#' @param x The target's value, as [targets::tar_read()] returns it.
#' @param target What the board knows about the target, from the store: a
#'   list with `name`, `format`, `bytes` (its size in the store) and `time`
#'   (when it was built). For a pattern, also `pattern`: `branches` (how
#'   many), `branch` (the one shown, or 0 for all of them combined),
#'   `branch_name` and `total_bytes`; `bytes`, `format` and `time` are then
#'   the branch's.
#' @param ... For future arguments.
#' @return A view, a named list of views, or `NULL`.
#' @examples
#' # In _targetsboard.R, for values of class "bootstrap_summary":
#' tar_board_preview.bootstrap_summary <- function(x, target, ...) {
#'   list(
#'     Estimates = htmltools::tags$pre(format(x$estimates)),
#'     Draws = tar_board_preview_plot(function() hist(x$draws))
#'   )
#' }
#' @export
tar_board_preview <- function(x, target, ...) {
  # A method from the project's _targetsboard.R comes first, also for a
  # class the board has its own method for: R would find the board's by name
  # in this namespace before any registered one.
  method <- project_preview_method(x)
  if (!is.null(method)) return(method(x, target, ...))
  UseMethod("tar_board_preview")
}

# The methods of the project's _targetsboard.R, by class: replaced in full
# each time the file is read.
project_methods <- new.env(parent = emptyenv())

project_preview_method <- function(x) {
  if (!length(ls(project_methods))) return(NULL)
  for (class in .class2(x)) {
    if (exists(class, envir = project_methods, inherits = FALSE)) return(get(class, envir = project_methods))
  }
  NULL
}

clear_project_methods <- function() rm(list = ls(project_methods), envir = project_methods)

# The project's other functions in _targetsboard.R: `connect`, its
# tar_board_connect() (#299, item 2).
project_hooks <- new.env(parent = emptyenv())

#' A plot, as a view of a value
#'
#' For [tar_board_preview()] methods: the board draws `plot` at the size of
#' the preview, again when it is resized or made full-screen.
#'
#' @param plot A plot to draw: a ggplot or another object that draws when
#'   printed, or a function that draws (base or grid graphics).
#' @return A view for [tar_board_preview()].
#' @examples
#' # A function that draws, with base graphics: the board calls it to draw.
#' view <- tar_board_preview_plot(function() hist(rnorm(100)))
#' class(view)
#'
#' # A ggplot: the board prints it to draw.
#' if (requireNamespace("ggplot2", quietly = TRUE)) {
#'   plot <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) + ggplot2::geom_point()
#'   view <- tar_board_preview_plot(plot)
#' }
#' @export
tar_board_preview_plot <- function(plot) {
  structure(list(plot = plot), class = "tar_board_preview_plot")
}

draw_preview_plot <- function(view) {
  if (is.function(view$plot)) view$plot() else print(view$plot)
  invisible()
}

#' @rdname tar_board_preview
#' @export
tar_board_preview.ggplot <- function(x, target, ...) {
  if (!rlang::is_installed("ggplot2")) return(NULL)
  tar_board_preview_plot(x)
}

#' @rdname tar_board_preview
#' @export
tar_board_preview.gg <- tar_board_preview.ggplot

#' @rdname tar_board_preview
#' @export
tar_board_preview.htmlwidget <- function(x, target, ...) x

#' @rdname tar_board_preview
#' @export
tar_board_preview.gt_tbl <- function(x, target, ...) {
  if (!rlang::is_installed("gt")) return(NULL)
  # Its CSS inline (as_raw_html()'s default), so none leaks into the board's
  # page; a wide or long table scrolls in its box (#472).
  shiny::div(class = "tb-preview-gt", style = "overflow: auto; max-height: 70vh;", shiny::HTML(gt::as_raw_html(x)))
}

#' @rdname tar_board_preview
#' @export
tar_board_preview.character <- function(x, target, ...) {
  if (!is_html_file_path(x)) {
    if (!is_plain_vector(x) || !length(x)) return(NULL)
    return(vector_view(x))
  }
  # A path to an HTML report, from a target that isn't a file target.
  path <- extract_html_file_path(x)[1]
  shiny::tagList(
    file_facts(path),
    html_view(path)
  )
}

#' @rdname tar_board_preview
#' @export
tar_board_preview.shiny.tag <- function(x, target, ...) x

#' @rdname tar_board_preview
#' @export
tar_board_preview.shiny.tag.list <- function(x, target, ...) x
