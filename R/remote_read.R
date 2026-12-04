#' Reading from a remote source, asked for and paid with care (#299, item 2)
#'
#' The shared piece of every read that leaves the store: a database glimpse
#' now, a cloud value (#131) later. It never runs by itself. A click asks
#' first: the source, what will run, the row cap and, on a billed
#' warehouse, the cost. A free or local source asks once per session; a
#' billed one every time. The read runs in a background process with a
#' timeout and a Cancel button. Its result is kept for the session only,
#' under a banner that says it's live, not the stored value.
#'
#' A request (a reactive, NULL when there's nothing to read) is a list:
#' - `key`: what the result is cached by, e.g. the target and its data hash;
#' - `source`: the source's name, shown: "DuckDB";
#' - `billed`: TRUE on a warehouse billed by use;
#' - `ready`: TRUE, or a tag that says why it can't run, shown with the
#'   disabled buttons;
#' - `actions`: a named list of actions, each with `label` (its button),
#'   `what` ("its first 100 rows") and `code` (what runs, shown);
#' - `start(action)`: starts the read, returning a callr process;
#' - `estimate(action)`, optional: starts a free estimate of what the read
#'   would process, a callr process returning bytes, shown in the dialog
#'   while it asks (BigQuery's dry run, part 3);
#' - `show(action, result)`: the result's view.
#' @noRd
NULL

remote_read_timeout <- function() getOption("targetsboard.glimpse_timeout", 30)

remote_read_ui <- function(id) shiny::uiOutput(shiny::NS(id, "body"))

#' @param request Reactive: a request, as above, or NULL.
#' @param actions The actions' names, as in every request's `actions`.
#' @param now The clock, replaced in tests.
#' @noRd
remote_read_server <- function(id, request, actions, now = Sys.time) {
  stopifnot(shiny::is.reactive(request))
  shiny::moduleServer(id, function(input, output, session) {
    ns <- session$ns
    cache <- new.env(parent = emptyenv()) # results, by key and action: this session only
    confirmed <- character() # sources asked once already, when free
    job <- shiny::reactiveVal(NULL)
    estimate <- shiny::reactiveVal(NULL) # the dialog's: list(process, started, source, text)
    shown <- shiny::reactiveVal(0) # a new result or failure to show
    failed <- new.env(parent = emptyenv())
    cache_key <- function(req, action) paste(req$key, action, sep = "\r")

    output$body <- shiny::renderUI({
      req <- request()
      shiny::req(req)
      shown()
      j <- job()
      ready <- isTRUE(req$ready)
      running <- !is.null(j) && identical(j$key, req$key)
      buttons <- lapply(names(req$actions), function(action) {
        shiny::actionButton(ns(paste0("ask_", action)), req$actions[[action]]$label,
                            class = "btn-sm btn-default", disabled = !ready || running)
      })
      results <- lapply(names(req$actions), function(action) {
        key <- cache_key(req, action)
        if (exists(key, envir = cache, inherits = FALSE)) {
          kept <- get(key, envir = cache)
          return(shiny::tagList(
            shiny::tags$p(class = "tb-remote-banner alert alert-info small py-1 px-2 mb-2", sprintf(
              "Live from %s, %s, %s: not the stored value.", req$source, format(kept$at, "%H:%M"), req$actions[[action]]$what
            )),
            req$show(action, kept$result)
          ))
        }
        if (exists(key, envir = failed, inherits = FALSE)) {
          return(shiny::tags$p(class = "tb-remote-error alert alert-warning small py-1 px-2", get(key, envir = failed)))
        }
      })
      shiny::tags$div(
        class = "tb-remote-read",
        shiny::tags$div(class = "d-flex flex-wrap align-items-center gap-2 mb-2", buttons,
          if (running) shiny::tagList(
            shiny::tags$span(class = "text-body-secondary", shiny::icon("spinner", class = "fa-spin"), paste0("Reading from ", req$source, "...")),
            shiny::actionButton(ns("cancel"), "Cancel", class = "btn-sm btn-link")
          )
        ),
        if (!ready) req$ready,
        results
      )
    })

    run <- function(req, action) {
      process <- req$start(action)
      job(list(key = req$key, action = action, cache = cache_key(req, action), process = process, started = now(),
               source = req$source))
    }
    ask <- function(action) {
      req <- shiny::isolate(request())
      shiny::req(req, isTRUE(req$ready), is.null(shiny::isolate(job())))
      if (!req$billed && req$source %in% confirmed) return(run(req, action))
      a <- req$actions[[action]]
      stop_estimate()
      if (req$billed && is.function(req$estimate)) {
        estimate(list(process = req$estimate(action), started = now(), source = req$source, text = NULL))
      }
      shiny::showModal(shiny::modalDialog(
        title = shiny::tagList(shiny::icon("database"), paste("Read from", req$source)),
        shiny::tags$p(sprintf("The board will connect to %s and read %s. It runs:", req$source, a$what)),
        shiny::tags$pre(class = "tb-preview-text language-sql", a$code),
        shiny::tags$p(class = "text-body-secondary", sprintf(
          "In a background process, with your _targetsboard.R's connection, for up to %s s. Nothing is stored.", remote_read_timeout()
        )),
        if (req$billed) {
          shiny::tags$p(class = "text-warning", shiny::icon("triangle-exclamation"),
                        "This warehouse bills by use: even with a row limit, a query may scan the whole table and be billed.")
        },
        if (req$billed && is.function(req$estimate)) shiny::uiOutput(ns("estimate")),
        footer = shiny::tagList(shiny::modalButton("Cancel"),
                                shiny::actionButton(ns(paste0("run_", action)), "Read", class = "btn-primary")),
        easyClose = TRUE
      ))
    }
    for (action in actions) local({
      a <- action
      shiny::observeEvent(input[[paste0("ask_", a)]], ask(a))
      shiny::observeEvent(input[[paste0("run_", a)]], {
        shiny::removeModal()
        stop_estimate()
        r <- request()
        shiny::req(r, is.null(job()))
        confirmed <<- union(confirmed, r$source)
        run(r, a)
      })
    })

    # The dialog's estimate: polled like the read, stopped at the same timeout.
    stop_estimate <- function() {
      e <- shiny::isolate(estimate())
      if (!is.null(e) && is.null(e$text) && e$process$is_alive()) e$process$kill()
      estimate(NULL)
    }
    output$estimate <- shiny::renderUI({
      e <- estimate()
      shiny::req(e)
      shiny::tags$p(
        class = "tb-remote-estimate",
        if (is.null(e$text)) shiny::tagList(shiny::icon("spinner", class = "fa-spin"), "Estimating with a dry run, which isn't billed...") else e$text
      )
    })
    shiny::observe({
      e <- estimate()
      shiny::req(e, is.null(e$text))
      elapsed <- as.numeric(difftime(now(), e$started, units = "secs"))
      if (e$process$is_alive() && elapsed < remote_read_timeout()) return(shiny::invalidateLater(500))
      text <- if (e$process$is_alive()) {
        e$process$kill()
        "The dry run took too long: no estimate."
      } else {
        bytes <- tryCatch(e$process$get_result(), error = function(err) err)
        if (inherits(bytes, "error")) {
          paste("The dry run failed:", cli::ansi_strip(conditionMessage(bytes$parent %||% bytes)))
        } else {
          sprintf("%s estimates it processes %s: what it bills for, before any free tier.", e$source, format_bytes(bytes))
        }
      }
      estimate(utils::modifyList(e, list(text = text)))
    })

    shiny::observeEvent(input$cancel, {
      j <- job()
      shiny::req(j)
      j$process$kill()
      job(NULL)
    })
    shiny::observe({
      j <- job()
      shiny::req(j)
      elapsed <- as.numeric(difftime(now(), j$started, units = "secs"))
      if (j$process$is_alive() && elapsed < remote_read_timeout()) return(shiny::invalidateLater(500))
      if (j$process$is_alive()) {
        j$process$kill()
        assign(j$cache, sprintf("Reading from %s took over %s s, so it was stopped.", j$source, remote_read_timeout()), envir = failed)
      } else {
        result <- tryCatch(j$process$get_result(), error = function(e) e)
        if (inherits(result, "error")) {
          message <- cli::ansi_strip(conditionMessage(result$parent %||% result))
          assign(j$cache, paste0("Reading from ", j$source, " failed: ", message), envir = failed)
        } else {
          if (exists(j$cache, envir = failed, inherits = FALSE)) rm(list = j$cache, envir = failed)
          assign(j$cache, list(result = result, at = now()), envir = cache)
        }
      }
      job(NULL)
      shown(shiny::isolate(shown()) + 1)
    })
  })
}
