#' The board's UI
#'
#' The top bar (chrome_ui()) holds only the title, the theme picker and the
#' dark mode button (theme_ui()), and the power button, which turns the board
#' off. The sidebar holds the board's
#' run controls, and the page the board: its script bar above its card of
#' tabs (board_ui()).
#'
#' @param metadata `targets::tar_visnetwork()$x`, for the first render.
#' @param script Path to the targets script.
#' @param layout The board's saved layout, from `read_board_layout()`, or NULL.
#' @import shiny bslib
#' @noRd
app_ui <- function(metadata, script = config_get("script"), layout = NULL,
                   scripts = NULL) {
  shiny::tagList(
    add_external_resources(),
    # Shiny 1.16 turns busy indicators on by default: the pollers keep the
    # server busy, so the bar would pulse for good and spinners resize the
    # page after the canvas is fitted. The board shows its own states.
    shiny::useBusyIndicators(spinners = FALSE, pulse = FALSE),
    # Which process serves the page: tar_board() waits for its own board,
    # not an older one still answering on the port (#465).
    tags$head(
      tags$meta(name = "targetsboard-pid", content = Sys.getpid()),
      # The switches' start values from options, before the page's scripts (#636).
      switch_start_script()
    ),
    page_sidebar(
      title = chrome_ui("chrome", theme_ui("theme")),
      theme = app_theme(),
      fillable = TRUE,
      sidebar = sidebar(
        title = "Control Panel",
        board_sidebar_ui("board")
      ),
      board_ui("board", metadata, script, scripts, layout)
    )
  )
}

# How the board's runs differ from tar_make(): off on every start, so a mode
# left on doesn't surprise the next session, unless an option turns one on
# (`values`: board_switches(), #636), a choice made on purpose, often in
# .Rprofile. They apply to every run the
# board starts. Without the internals they rely on (run_modes_supported()),
# they are disabled, and say what to add to the script instead.
run_mode_switches <- function(supported = run_modes_supported(), ns = identity,
                              values = board_switches()) {
  switches <- list(
    keep_going = list(
      label = "Keep going after errors", icon = "forward",
      help = "Build the other targets after one errors.",
      line = 'tar_option_set(error = "continue")'
    ),
    stop_at_warnings = list(
      label = "Stop at warnings", icon = "triangle-exclamation",
      help = "A target's first warning becomes an error, with a workspace and a traceback.",
      line = NULL
    )
  )
  tags$div(
    class = "tb-run-modes",
    lapply(names(switches), function(id) {
      mode <- switches[[id]]
      title <- if (supported) {
        mode$help
      } else if (!is.null(mode$line)) {
        paste0("Not available with this version of targets: add ", mode$line, " to the script instead.")
      } else {
        "Not available with this version of targets."
      }
      input <- bslib::input_switch(ns(id), rail_label(mode$label, mode$icon), value = supported && isTRUE(values[[id]]))
      if (!supported) {
        input <- htmltools::tagQuery(input)$find("input")$addAttrs(disabled = NA)$allTags()
      }
      tags$div(title = paste0(mode$label, ": ", title), input)
    })
  )
}

# A label the Control Panel's icon rail shows as its icon alone (#403): the
# text stays for screen readers. Expanded, the text alone.
rail_label <- function(label, icon) {
  tagList(shiny::icon(icon, class = "tb-rail-icon"), tags$span(class = "tb-rail-label", label))
}

# A thin line before a group of the rail (`modes` or `view`); expanded, nothing.
rail_separator <- function(group) tags$hr(class = paste0("tb-rail-sep tb-rail-sep-", group), `aria-hidden` = "true")

#' The script bar's path: free text, as a browser's address bar.
#' `suggestions` names the datalist of suggestions, which a list under the
#' field shows, all of them when it gets the focus, filtered as one types
#' (data-tb-suggest); Enter clicks `load` (data-tb-enter, srcjs/actions.js).
#' A text input Shiny binds by its class.
#' @noRd
script_input <- function(script, id = "script", suggestions = NULL, load = NULL) {
  shiny::tags$input(
    id = id, type = "text", value = script,
    class = "form-control shiny-input-text tb-address-path",
    placeholder = "Path to a targets script", `aria-label` = "Script",
    spellcheck = "false", autocomplete = "off",
    `data-tb-suggest` = suggestions, `data-tb-enter` = load,
    role = "combobox", `aria-autocomplete` = "list", `aria-expanded` = "false"
  )
}

#' The scripts the script bar suggests: the launch script first, then the
#' others, each once.
#' @noRd
script_choices <- function(script, scripts = NULL) {
  if (!is.null(scripts) && !is.character(scripts)) {
    stop("`scripts` must be a character vector of paths to targets scripts.", call. = FALSE)
  }
  unique(c(script, scripts))
}
