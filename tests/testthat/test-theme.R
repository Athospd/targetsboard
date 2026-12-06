test_that("board_themes() lists Targets board first, then Bootswatch presets", {
  themes <- board_themes()
  expect_equal(themes$name[1], "Targets board")
  expect_true(is.na(themes$preset[1]))
  expect_false(anyDuplicated(themes$name) > 0)
  expect_equal(unique(themes$kind), c("board", "own", "editor", "bootswatch"))
  expect_equal(themes$name[themes$kind == "own"], names(board_own_palettes()))
  expect_true(all(themes$preset[themes$kind == "bootswatch"] %in% bslib::bootswatch_themes(5)))
  expect_true(all(is.na(themes$preset[themes$kind != "bootswatch"])))
  expect_equal(themes$name[themes$kind == "editor"], names(board_palettes()))
  expect_type(themes$dark_only, "logical")
})

test_that("app_theme() is the board's own look by default, and a preset by name", {
  withr::local_options(targetsboard.theme = NULL)
  own <- app_theme()
  expect_s3_class(own, "bs_theme")
  expect_equal(bslib::theme_version(own), "5")
  expect_null(bslib::theme_bootswatch(own))

  cosmo <- app_theme("Cosmo")
  expect_equal(bslib::theme_bootswatch(cosmo), "cosmo")
  expect_equal(unname(bslib::bs_get_variables(cosmo, "min-contrast-ratio")), "4.5")

  withr::local_options(targetsboard.theme = "Minty")
  expect_equal(bslib::theme_bootswatch(app_theme()), "minty")
  # Taken out of the list: an unknown theme now.
  for (gone in c("Brite", "Flatly", "Litera", "Lux", "Sketchy", "Yeti", "Cerulean", "Quartz", "Solar", "United", "Zephyr")) {
    expect_error(app_theme(gone), "Unknown board theme")
  }
})

test_that("an unknown theme is an error that lists the themes", {
  expect_error(app_theme("Nope"), "Unknown board theme: Nope")
  expect_error(app_theme("Nope"), "Targets board, Flow, Catppuccin")
  withr::local_options(targetsboard.theme = 3)
  expect_error(board_theme_option(), "Unknown board theme")
})

test_that("a palette has a dark variant, and a light one unless the theme is dark-only", {
  palettes <- c(board_own_palettes(), board_palettes())
  themes <- board_themes()
  for (name in names(palettes)) {
    palette <- palettes[[name]]
    dark_only <- themes$dark_only[themes$name == name]
    modes <- palette[names(palette) != "code_font"]
    expect_named(modes, if (dark_only) "dark" else c("light", "dark"))
    for (mode in modes) {
      expect_true(all(c("bg", "fg", "muted", "primary", "success", "info", "warning", "danger") %in% names(mode)))
      colours <- mode[!names(mode) %in% c("link", "emphasis_tint")]
      expect_true(all(grepl("^#[0-9a-f]{6}$", colours)), label = name)
    }
  }
})

test_that("an editor theme's colours are the page's, in both modes", {
  theme <- app_theme("Catppuccin")
  expect_s3_class(theme, "bs_theme")
  expect_null(bslib::theme_bootswatch(theme))
  vars <- bslib::bs_get_variables(theme, c("body-bg", "body-color", "primary", "body-bg-dark", "body-color-dark", "min-contrast-ratio"))
  expect_equal(tolower(unname(vars)), c("#eff1f5", "#4c4f69", "#1e66f5", "#1e1e2e", "#cdd6f4", "4.5"))
})

test_that("the picker groups the themes, Targets board first", {
  choices <- board_theme_choices()
  expect_equal(names(choices), c("Targets board", "Flow", "Editor themes", "Bootswatch"))
  expect_equal(choices[["Editor themes"]], names(board_palettes()))
  html <- as.character(theme_ui("theme", theme = "Targets board"))
  expect_match(html, '<option value="Targets board" selected>Targets board</option>\\s*<option value="Flow">')
  expect_match(html, '<optgroup label="Bootswatch">', fixed = TRUE)
})

test_that("a dark-only palette is dark only, and Flow is the board's own", {
  themes <- board_themes()
  expect_true(themes$dark_only[themes$name == "Glow Night"])
  expect_false(themes$dark_only[themes$name == "Flow"])
  vars <- bslib::bs_get_variables(app_theme("Glow Night"), c("body-bg", "body-bg-dark", "link-color-dark"))
  expect_equal(tolower(unname(vars)), c("#ffffff", "#070425", "#ff068b"))
  expect_equal(names(board_theme_choices())[1:3], c("Targets board", "Flow", "Editor themes"))
  html <- as.character(theme_ui("theme", theme = "Targets board"))
  expect_match(html, '<option value="Flow">Flow</option>\\s*<optgroup label="Editor themes">')
})

test_that("GitHub is Primer's colours, with GitHub's code font (#439)", {
  vars <- bslib::bs_get_variables(app_theme("GitHub"), c(
    "body-bg", "body-color", "primary", "info", "body-bg-dark", "body-color-dark", "font-family-monospace"
  ))
  expect_equal(tolower(unname(vars[1:6])), c("#ffffff", "#1f2328", "#0969da", "#8250df", "#0d1117", "#e6edf3"))
  expect_match(vars[["font-family-monospace"]], "^ui-monospace, SFMono-Regular")
  # A palette without a code font keeps Bootstrap's.
  expect_equal(
    bslib::bs_get_variables(app_theme("Nord"), "font-family-monospace"),
    bslib::bs_get_variables(bslib::bs_theme(version = 5), "font-family-monospace")
  )
})

test_that("2077 is dark only: cyan primary, the theme's pink-red for errors, hot pink links (#440)", {
  themes <- board_themes()
  expect_true(themes$dark_only[themes$name == "2077"])
  vars <- bslib::bs_get_variables(app_theme("2077"), c("body-bg-dark", "body-color-dark", "link-color-dark"))
  expect_equal(tolower(unname(vars)), c("#030d22", "#fdfeff", "#ff2e97"))
  expect_equal(board_palettes()[["2077"]]$dark[c("primary", "danger", "muted")],
               c(primary = "#0ef3ff", danger = "#ee1682", muted = "#a6aab2"))
})

test_that("a theme of your own: a bs_theme() comes first as Your theme, its colours the board's (#614)", {
  mine <- bslib::bs_theme(version = 5, primary = "#7b2cbf")
  withr::local_options(targetsboard.theme = mine)
  expect_equal(board_theme_option(), "Your theme")
  expect_equal(board_themes()$name[[1]], "Your theme")
  expect_equal(board_themes()$kind[[1]], "custom")
  expect_equal(board_theme_choices()[[1]], "Your theme")
  expect_false(theme_is_dark_only("Your theme"))
  theme <- app_theme("Your theme")
  expect_true(bslib::is_bs_theme(theme))
  expect_equal(tolower(bslib::bs_get_variables(theme, "primary")[["primary"]]), "#7b2cbf")
  # The board's colours come from it, as a Bootswatch preset's.
  dep <- Filter(function(d) d$name == "bootstrap", bslib::bs_theme_dependencies(theme))[[1]]
  css <- paste(readLines(file.path(dep$src$file, dep$stylesheet), warn = FALSE), collapse = "
")
  expect_match(css, "--tb-theme-canvas-bg", fixed = TRUE)
  expect_match(css, "#7b2cbf", ignore.case = TRUE)
})

test_that("a theme of your own must be Bootstrap 5's, and warns when its text won't read (#614)", {
  withr::local_options(targetsboard.theme = bslib::bs_theme(version = 4))
  expect_error(board_theme_option(), "Bootstrap 4's", fixed = TRUE)
  withr::local_options(targetsboard.theme = bslib::bs_theme(version = 5, bg = "#ffffff", fg = "#dddddd"))
  warned <- testthat::capture_warnings(board_theme_option())
  expect_match(warned, "in light mode, under the 4.5:1", fixed = TRUE, all = FALSE)
  expect_equal(round(contrast_ratio("#000000", "#ffffff"), 1), 21)
  expect_true(is.na(contrast_ratio("var(--x)", "#ffffff")))
  withr::local_options(targetsboard.theme = "Nope")
  expect_error(board_theme_option(), "bs_theme(version = 5", fixed = TRUE)
})
