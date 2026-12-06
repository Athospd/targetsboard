# The board's look, in two places:
#
# - The page (sidebar, tabs, inputs, previews): app_theme(), a Bootstrap 5
#   theme. Our CSS (inst/app/www/index.css) reads its colours as `--bs-*`
#   variables, so it follows the theme and the dark mode switch.
# - The graph widget: the `--tb-*` colour tokens at the top of
#   srcjs/targetsboardCustomCSS.css, with light and dark values. The widget
#   must look right outside the app too, so it keeps its own.
#
# Text sizes: Bootstrap's body size and the --tb-font-size-* scale at the top
# of index.css. Buttons: one style, bslib's default (`btn-default`), in two
# sizes, the sidebar's and `btn-sm`; on the canvas, the toolbar's button.

# The board's themes: the picker's list, in its order, by kind (its groups):
# - "board": "Targets board", the board's own look and the default.
# - "own": themes of the board's own, from a palette (board_own_palettes()).
# - "editor": the palettes of popular editor themes (board_palettes()).
# - "bootswatch": Bootswatch presets.
# All pass the contrast checks in test-browser-themes.R, in both modes, or
# in dark mode for a dark-only one (the page keeps it in dark mode). Of
# Bootswatch 5's, left out: journal (its buttons), morph (its light mode)
# and spacelab (text just under 4.5); and by choice brite, cyborg, flatly,
# cerulean, litera, lumen, lux, materia, quartz, sandstone, simplex, sketchy,
# slate, solar, superhero, united, yeti and zephyr (#437).
# `preset`: a Bootswatch preset's name. `dark_only`: the theme is dark in
# light mode too (a palette with no light variant).
# A theme of your own (#614), when the option is a bs_theme(), comes first:
# "Your theme", of kind "custom".
board_themes <- function() {
  presets <- c("cosmo", "darkly", "minty", "pulse", "vapor")
  own <- names(board_own_palettes())
  editors <- names(board_palettes())
  palettes <- c(board_own_palettes(), board_palettes())
  custom <- !is.null(custom_theme())
  data.frame(
    name = c(if (custom) custom_theme_name, "Targets board", own, editors, tools::toTitleCase(presets)),
    kind = rep(
      c("custom", "board", "own", "editor", "bootswatch"),
      c(custom, 1, length(own), length(editors), length(presets))
    ),
    preset = c(rep(NA, custom), NA, rep(NA, length(palettes)), presets),
    dark_only = c(
      rep(FALSE, custom), FALSE, vapply(palettes, function(p) is.null(p$light), logical(1)),
      presets %in% c("darkly", "vapor")
    ),
    row.names = NULL
  )
}

# A theme of your own (#614): `options(targetsboard.theme = )` set to a
# Bootstrap 5 bslib::bs_theme(), a _brand.yml's through bs_theme(brand = ).
# NULL when the option names one of the board's.
custom_theme_name <- "Your theme"
custom_theme <- function() {
  theme <- getOption("targetsboard.theme")
  if (bslib::is_bs_theme(theme)) theme
}

# The picker's choices: the themes in groups. "Targets board" and the
# board's own themes first, not in a group.
board_theme_choices <- function(themes = board_themes()) {
  own <- themes$name[themes$kind %in% c("custom", "board", "own")]
  c(
    as.list(stats::setNames(own, own)),
    list(
      "Editor themes" = themes$name[themes$kind == "editor"],
      "Bootswatch" = themes$name[themes$kind == "bootswatch"]
    )
  )
}

# A palette theme's palette, by name: the board's own or an editor's.
theme_palette <- function(name) c(board_own_palettes(), board_palettes())[[name]]

#' The app's Bootstrap theme
#'
#' One of `board_themes()`, by name: the page's Bootstrap 5 theme, pinned to
#' Bootstrap 5 whatever bslib's default becomes, with the board's own colours
#' as rules. "Targets board" sets none of them: the widget's tokens keep
#' their own values (the beige canvas). A Bootswatch preset sets the canvas
#' from its colours, so a dark preset gets a dark canvas, asks Bootstrap for
#' readable text on its buttons, and darkens its inactive tabs' text. An
#' editor theme does the same with its palette's colours, in each mode
#' (palette_theme()).
#' @param name The theme's name: the `targetsboard.theme` option, or
#'   "Targets board".
#' @return A [bslib::bs_theme()].
#' @noRd
app_theme <- function(name = board_theme_option()) {
  themes <- board_themes()
  check_board_theme(name)
  theme <- themes[themes$name == name, ]
  if (theme$kind == "board") return(bslib::bs_theme(version = 5))
  # Your own: its board colours from its own, as a Bootswatch preset's.
  if (theme$kind == "custom") {
    return(custom_theme() |>
      bslib::bs_add_variables("min-contrast-ratio" = 4.5) |>
      bslib::bs_add_rules(preset_rules))
  }
  if (theme$kind %in% c("own", "editor")) return(palette_theme(theme_palette(name)))
  preset <- theme$preset
  bslib::bs_theme(
    version = 5, preset = preset,
    # Bootswatch lowers it, and some presets then put white text on light
    # buttons; Bootstrap's own 4.5 picks dark text there.
    "min-contrast-ratio" = 4.5
  ) |>
    bslib::bs_add_rules(preset_rules)
}

# A theme's board colours, for a Bootswatch or an editor theme. The widget's
# tokens read --tb-theme-* when a theme sets them (targetsboardCustomCSS.css),
# in both modes: derived from --bs-*, they follow the mode themselves. The
# mixes were measured in every theme and mode (test-browser-themes.R checks
# them):
# - A status takes a theme colour: up to date success, outdated info,
#   errored danger, running warning. Its fill: 15% of it over Bootstrap's
#   subtle background of it; its text and outline: Bootstrap's emphasis of
#   it, 25% of the way to the page's strongest text. A solid accent with
#   the page's text read under 2 in some themes.
# - The warning mark and an errored branch's badge as the running and
#   errored targets; the spinner as a running target's text.
# - Edges: 80% of the text over the page (75% read 2.8 in Solarized's
#   light mode); a selected one, the strongest
#   text. Into a running target: the running colour.
# - Selection, the focus ring: primary halfway to the strongest text (a
#   theme's primary alone vanished on Lux's dark canvas).
# - The controls: the page's surfaces, as the Tidy buttons.
preset_rules <- "
:root {
  --tb-theme-canvas-bg: color-mix(in srgb, var(--bs-body-bg) 92%, var(--bs-primary));
  --tb-theme-canvas-marks: color-mix(in srgb, var(--bs-body-color) 35%, transparent);
  --tb-theme-minimap-bg: var(--bs-body-bg);
  --tb-theme-minimap-mask: color-mix(in srgb, var(--bs-body-color) 12%, transparent);
  --tb-theme-status-uptodate: color-mix(in srgb, var(--bs-success) 15%, var(--bs-success-bg-subtle));
  --tb-theme-status-uptodate-text: color-mix(in srgb, var(--bs-success-text-emphasis) 75%, var(--bs-emphasis-color));
  --tb-theme-status-uptodate-border: var(--tb-theme-status-uptodate-text);
  --tb-theme-status-outdated: color-mix(in srgb, var(--bs-info) 15%, var(--bs-info-bg-subtle));
  --tb-theme-status-outdated-text: color-mix(in srgb, var(--bs-info-text-emphasis) 75%, var(--bs-emphasis-color));
  --tb-theme-status-outdated-border: var(--tb-theme-status-outdated-text);
  --tb-theme-status-errored: color-mix(in srgb, var(--bs-danger) 15%, var(--bs-danger-bg-subtle));
  --tb-theme-status-errored-text: color-mix(in srgb, var(--bs-danger-text-emphasis) 75%, var(--bs-emphasis-color));
  --tb-theme-status-errored-border: var(--tb-theme-status-errored-text);
  --tb-theme-status-running: color-mix(in srgb, var(--bs-warning) 15%, var(--bs-warning-bg-subtle));
  --tb-theme-status-running-text: color-mix(in srgb, var(--bs-warning-text-emphasis) 75%, var(--bs-emphasis-color));
  --tb-theme-status-running-border: var(--tb-theme-status-running-text);
  --tb-theme-spinner: var(--tb-theme-status-running-text);
  --tb-theme-warning: var(--tb-theme-status-running);
  --tb-theme-warning-text: var(--tb-theme-status-running-text);
  --tb-theme-danger: var(--tb-theme-status-errored);
  --tb-theme-danger-text: var(--tb-theme-status-errored-text);
  --tb-theme-node-border: color-mix(in srgb, var(--bs-body-color) 80%, var(--bs-body-bg));
  --tb-theme-handle: var(--tb-theme-node-border);
  --tb-theme-handle-border: var(--bs-body-bg);
  --tb-theme-edge: color-mix(in srgb, var(--bs-body-color) 80%, var(--bs-body-bg));
  --tb-theme-edge-selected: var(--bs-emphasis-color);
  --tb-theme-edge-running: var(--tb-theme-status-running-text);
  --tb-theme-edge-running-selected: var(--bs-emphasis-color);
  --tb-theme-focus-ring: color-mix(in srgb, var(--bs-primary) 50%, var(--bs-emphasis-color));
  --tb-theme-node-selected-border: var(--tb-theme-focus-ring);
  --tb-theme-selection-bg: color-mix(in srgb, var(--tb-theme-focus-ring) 10%, transparent);
  --tb-theme-selection-border: var(--tb-theme-focus-ring);
  --tb-theme-controls-bg: var(--bs-body-bg);
  --tb-theme-controls-bg-hover: var(--bs-tertiary-bg);
  --tb-theme-controls-color: var(--bs-body-color);
  --tb-theme-controls-color-hover: var(--bs-emphasis-color);
  --tb-theme-controls-border: var(--bs-border-color);
}
/* A preset's link colour can be faint on its page; the tabs take its text. */
#board-view .nav-link:not(.active) {
  --bs-nav-link-color: var(--bs-secondary-color);
  --bs-nav-link-hover-color: var(--bs-emphasis-color);
}
"

# The board's own palette themes:
# - Flow: React Flow's website (reactflow.dev): its pink, hsl(333 100% 50%),
#   on its white and near-black pages, with its slate text, and its
#   Tailwind accents (600 or 500 in light mode, 400 in dark), from its
#   stylesheets' --primary, --foreground, --muted-foreground, --border.
# As board_palettes(), below.
board_own_palettes <- function() {
  list(
    "Flow" = list(
      light = c(
        bg = "#ffffff", fg = "#0f172a", surface = "#f1f5f9", border = "#e2e8f0",
        muted = "#64748b", primary = "#ff0073", success = "#00a544", info = "#3080ff",
        warning = "#fe6e00", danger = "#fb2c36",
        link = "shade-color(#ff0073, 20%)"
      ),
      dark = c(
        bg = "#111111", fg = "#ffffff", surface = "#171717", border = "#333333",
        muted = "#97a3b4", primary = "#ff0073", success = "#05df72", info = "#54a2ff",
        warning = "#ff8b1a", danger = "#ff6568"
      )
    )
  )
}

# Editor themes: palettes of popular editor themes (vscodethemes.com), each
# with a light and a dark variant, so the board's two modes both get the
# theme's own colours, or a dark one only, and the theme is dark-only. Hex
# values from each theme's official source:
# - Catppuccin: Latte and Mocha (github.com/catppuccin/palette, MIT).
# - Tokyo Night: Light and Night (github.com/enkia/tokyo-night-vscode-theme).
# - Nord: Snow Storm and Polar Night, with Frost and Aurora
#   (github.com/nordtheme/nord, MIT).
# - Gruvbox: light (faded accents) and dark (bright accents)
#   (github.com/morhetz/gruvbox, MIT/X11).
# - Solarized: light and dark, Ethan Schoonover's palette, as Ryan Olson's
#   "Solarized" for VS Code (github.com/ryanolsonx/vscode-solarized-theme,
#   MIT). Its text: base01 on light, base1 on dark, a step stronger than
#   the editor's body text, for small text on the board.
# - GitHub: GitHub Light Default and GitHub Dark Default
#   (github.com/primer/github-vscode-theme, MIT): @primer/primitives 7.10.0
#   with the theme's overrides. Outdated is Primer's purple (done.fg): its
#   blue is the accent, and an outdated target would look selected (#439).
# - Glow Night: dark only (genta.glow-night, the VS Code extension's theme
#   file; github.com/gentabelardi/GlowNight): its page and pink, and its
#   syntax colours as the accents.
# - 2077: dark only (github.com/endormi/vscode-2077-theme v1.5.3, its theme
#   file's colours; the repo has no license file, so only hex values, no
#   file copied). Neon cyan primary and the theme's pink-red for errors, so
#   a focused target and an errored one differ; its hot pink as links. Its
#   muted text, which the theme lacks: 65% of its text on its page (#440).
# Per mode: bg, fg (text), surface (secondary background), border, muted
# (secondary text), and the accents; a value left out is Bootstrap's own,
# from bg and fg. `link`: the mode's link colour, a Sass expression, when
# its primary is too faint for text on its bg. `emphasis_tint` (dark only):
# how much lighter than the accents their emphasis is, as a status's label,
# for mid-tone accents. `code_font` (beside `light` and `dark`): the
# theme's monospace font stack, for everything that shows code.
board_palettes <- function() {
  list(
    "Catppuccin" = list(
      light = c(
        bg = "#eff1f5", fg = "#4c4f69", surface = "#e6e9ef", border = "#ccd0da",
        muted = "#6c6f85", primary = "#1e66f5", success = "#40a02b", info = "#209fb5",
        warning = "#df8e1d", danger = "#d20f39"
      ),
      dark = c(
        bg = "#1e1e2e", fg = "#cdd6f4", surface = "#181825", border = "#45475a",
        muted = "#a6adc8", primary = "#89b4fa", success = "#a6e3a1", info = "#74c7ec",
        warning = "#f9e2af", danger = "#f38ba8"
      )
    ),
    "Tokyo Night" = list(
      light = c(
        bg = "#e6e7ed", fg = "#343b58", surface = "#d6d8df",
        muted = "#707280", primary = "#2959aa", success = "#385f0d", info = "#006c86",
        warning = "#8f5e15", danger = "#8c4351"
      ),
      dark = c(
        bg = "#1a1b26", fg = "#c0caf5", surface = "#16161e", border = "#414868",
        muted = "#9aa5ce", primary = "#7aa2f7", success = "#9ece6a", info = "#7dcfff",
        warning = "#e0af68", danger = "#f7768e"
      )
    ),
    "Nord" = list(
      light = c(
        bg = "#eceff4", fg = "#2e3440", surface = "#e5e9f0", border = "#d8dee9",
        muted = "#4c566a", primary = "#5e81ac", success = "#a3be8c", info = "#88c0d0",
        warning = "#ebcb8b", danger = "#bf616a",
        link = "shade-color(#5e81ac, 25%)"
      ),
      dark = c(
        bg = "#2e3440", fg = "#eceff4", surface = "#3b4252", border = "#4c566a",
        muted = "#d8dee9", primary = "#88c0d0", success = "#a3be8c", info = "#8fbcbb",
        warning = "#ebcb8b", danger = "#bf616a"
      )
    ),
    "Gruvbox" = list(
      light = c(
        bg = "#fbf1c7", fg = "#3c3836", surface = "#f2e5bc", border = "#d5c4a1",
        muted = "#7c6f64", primary = "#076678", success = "#79740e", info = "#427b58",
        warning = "#b57614", danger = "#9d0006"
      ),
      dark = c(
        bg = "#282828", fg = "#ebdbb2", surface = "#32302f", border = "#504945",
        muted = "#a89984", primary = "#83a598", success = "#b8bb26", info = "#8ec07c",
        warning = "#fabd2f", danger = "#fb4934"
      )
    ),
    "Solarized" = list(
      light = c(
        bg = "#fdf6e3", fg = "#586e75", surface = "#eee8d5", border = "#ddd6c1",
        muted = "#657b83", primary = "#268bd2", success = "#859900", info = "#2aa198",
        warning = "#b58900", danger = "#dc322f",
        link = "shade-color(#268bd2, 25%)"
      ),
      dark = c(
        bg = "#002b36", fg = "#93a1a1", surface = "#073642", border = "#586e75",
        muted = "#839496", primary = "#268bd2", success = "#859900", info = "#2aa198",
        warning = "#b58900", danger = "#dc322f",
        link = "tint-color(#268bd2, 25%)", emphasis_tint = "40%"
      )
    ),
    "GitHub" = list(
      light = c(
        bg = "#ffffff", fg = "#1f2328", surface = "#f6f8fa", border = "#d0d7de",
        muted = "#656d76", primary = "#0969da", success = "#1a7f37", info = "#8250df",
        warning = "#9a6700", danger = "#cf222e"
      ),
      dark = c(
        bg = "#0d1117", fg = "#e6edf3", surface = "#161b22", border = "#30363d",
        muted = "#7d8590", primary = "#2f81f7", success = "#3fb950", info = "#a371f7",
        warning = "#d29922", danger = "#f85149"
      ),
      code_font = "ui-monospace, SFMono-Regular, \"SF Mono\", Menlo, Consolas, \"Liberation Mono\", monospace"
    ),
    "Glow Night" = list(
      dark = c(
        bg = "#070425", fg = "#58c4c4", surface = "#0d0935", border = "#484291",
        muted = "#65737e", primary = "#e4097e", success = "#c3e88d", info = "#89ddff",
        warning = "#ffcb6b", danger = "#ff5370", link = "#ff068b",
        emphasis_tint = "25%"
      )
    ),
    "2077" = list(
      dark = c(
        bg = "#030d22", fg = "#fdfeff", surface = "#0a0631", border = "#150f53",
        muted = "#a6aab2", primary = "#0ef3ff", success = "#06ad00", info = "#af21e7",
        warning = "#ffd400", danger = "#ee1682", link = "#ff2e97",
        emphasis_tint = "25%"
      )
    )
  )
}

# A palette's theme: Bootstrap 5 with its light colours as the theme's, its
# dark colours as Bootstrap 5.3's dark mode's (the *-dark Sass variables), and
# its dark accents as rules: Bootstrap compiles the accents for light mode
# only. With the presets' rules: the canvas from its own colours. A dark-only
# palette's light mode, never shown, keeps Bootstrap's own page with its
# accents: bslib derives the dark mode's greys (the default button's) from
# the light mode's bg and fg, which a dark bg turns dark.
palette_theme <- function(palette) {
  dark <- palette$dark
  light <- palette$light
  if (is.null(light)) {
    light <- c(bg = "#ffffff", fg = "#212529", surface = "#f8f9fa", muted = "#6c757d",
      dark[c("primary", "success", "info", "warning", "danger")])
  }
  accents <- c("primary", "success", "info", "warning", "danger")
  optional <- function(colours, name) if (name %in% names(colours)) colours[[name]]
  # Dark mode's emphasis of an accent (a status's label): the accent, or
  # lighter by `emphasis_tint` for mid-tone accents on a dark page.
  emphasis_dark <- dark[accents]
  if ("emphasis_tint" %in% names(dark)) {
    emphasis_dark <- sprintf("tint-color(%s, %s)", emphasis_dark, dark[["emphasis_tint"]])
  }
  vars <- c(
    list(
      version = 5, bg = light[["bg"]], fg = light[["fg"]],
      "min-contrast-ratio" = 4.5,
      # bslib mixes the text from fg and bg: the palette's own, exactly.
      "body-color" = light[["fg"]],
      "body-secondary-color" = light[["muted"]],
      "body-secondary-bg" = light[["surface"]],
      "body-tertiary-bg" = light[["surface"]],
      "border-color" = optional(light, "border"),
      "link-color" = optional(light, "link"),
      "body-bg-dark" = dark[["bg"]],
      "body-color-dark" = dark[["fg"]],
      "body-emphasis-color-dark" = dark[["fg"]],
      "body-secondary-color-dark" = dark[["muted"]],
      "body-secondary-bg-dark" = dark[["surface"]],
      "body-tertiary-bg-dark" = dark[["surface"]],
      "border-color-dark" = optional(dark, "border"),
      "link-color-dark" = if ("link" %in% names(dark)) dark[["link"]] else dark[["primary"]],
      "link-hover-color-dark" = dark[["fg"]],
      "font-family-monospace" = palette$code_font
    ),
    as.list(light[accents]),
    stats::setNames(as.list(emphasis_dark), paste0(accents, "-text-emphasis-dark"))
  )
  vars <- vars[!vapply(vars, is.null, logical(1))]
  dark_accents <- vapply(accents, function(accent) {
    rgb <- paste(grDevices::col2rgb(dark[[accent]])[, 1], collapse = ", ")
    sprintf("  --bs-%s: %s;\n  --bs-%s-rgb: %s;", accent, dark[[accent]], accent, rgb)
  }, character(1))
  do.call(bslib::bs_theme, vars) |>
    bslib::bs_add_rules(c(
      preset_rules,
      paste0("[data-bs-theme=\"dark\"] {\n", paste(dark_accents, collapse = "\n"), "\n}")
    ))
}

# The theme the board starts with: the `targetsboard.theme` option, checked.
board_theme_option <- function() {
  option <- getOption("targetsboard.theme", "Targets board")
  if (bslib::is_bs_theme(option)) {
    check_custom_theme(option)
    return(custom_theme_name)
  }
  check_board_theme(option)
}

# A theme of your own must be Bootstrap 5's, as the board is. Its page text
# should read on its background, 4.5:1 as WCAG asks, in both modes: the
# board's own themes are checked for it, a custom one only warns.
check_custom_theme <- function(theme) {
  version <- bslib::theme_version(theme)
  if (!identical(as.character(version), "5")) {
    rlang::abort(sprintf("Your board theme is Bootstrap %s's: the board needs `bslib::bs_theme(version = 5)`.", version), call = NULL)
  }
  colors <- tryCatch(
    bslib::bs_get_variables(theme, c("body-bg", "body-color", "body-bg-dark", "body-color-dark")),
    error = function(e) NULL
  )
  if (is.null(colors)) return(invisible(theme))
  for (mode in c("light", "dark")) {
    suffix <- if (mode == "dark") "-dark" else ""
    ratio <- contrast_ratio(colors[[paste0("body-color", suffix)]], colors[[paste0("body-bg", suffix)]])
    if (!is.na(ratio) && ratio < 4.5) {
      rlang::warn(sprintf(
        "Your board theme's text reads %.1f:1 on its background in %s mode, under the 4.5:1 that keeps it readable.",
        ratio, mode
      ))
    }
  }
  invisible(theme)
}

# WCAG's contrast ratio of two colours, or NA for one R can't read (a CSS
# expression).
contrast_ratio <- function(a, b) {
  luminance <- function(color) {
    rgb <- tryCatch(grDevices::col2rgb(color)[, 1] / 255, error = function(e) NULL)
    if (is.null(rgb)) return(NA_real_)
    rgb <- ifelse(rgb <= 0.03928, rgb / 12.92, ((rgb + 0.055) / 1.055)^2.4)
    sum(c(0.2126, 0.7152, 0.0722) * rgb)
  }
  l <- c(luminance(a), luminance(b))
  (max(l) + 0.05) / (min(l) + 0.05)
}

check_board_theme <- function(name) {
  themes <- board_themes()$name
  if (!rlang::is_string(name) || !name %in% themes) {
    rlang::abort(c(
      sprintf("Unknown board theme: %s.", format(name)),
      i = paste("Themes:", paste(themes, collapse = ", ")),
      i = "Or a theme of your own: `bslib::bs_theme(version = 5, ...)`."
    ), call = NULL)
  }
  name
}
