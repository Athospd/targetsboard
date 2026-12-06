# Every theme of board_themes() on the real board, in light and dark mode:
# its text is readable (WCAG contrast), and its canvas is its own. Slow (one
# board per theme): on CI it runs on Linux only.

test_that("every board theme keeps the board readable, in both modes", {
  skip_if(nzchar(Sys.getenv("CI")) && Sys.info()[["sysname"]] != "Linux", "Linux CI only")
  dir <- local_pipeline(make = TRUE)
  themes <- board_themes()
  # tbContrast() from helper-browser.R, installed in each board below.
  contrast_js <- paste(
    "(() => { const ct = window.tbContrast;",
    "return { heading: ct('.sidebar-title'), run_all: ct('#board-run-all'), refresh: ct('#board-script-refresh'),",
    "  tab: ct('#board-view .nav-link:not(.active)'), toolbar: ct('.tb-node-toolbar button'), picker: ct('#theme-pick'),",
    "  switch: ct('.tb-mode-button'), copy: (() => { const p = document.createElement('button');",
    "    p.className = 'tb-copy-code'; p.id = 'tb-probe-copy'; p.textContent = 'targets::tar_read(b)';",
    "    document.body.appendChild(p); const r = ct('#tb-probe-copy'); p.remove(); return r; })(),",
    "  canvas: getComputedStyle(document.querySelector('.react-flow')).backgroundColor }; })()"
  )
  # The canvas's colours, as the widget resolves its tokens: a status's text
  # on its fill, and the marks (outline, edges, focus ring) on the canvas.
  canvas_js <- paste(
    "(() => { const wrap = document.querySelector('.reactflow-wrapper'); const probe = document.createElement('div'); wrap.appendChild(probe);",
    "const rgb = css => { probe.style.color = css; const c = getComputedStyle(probe).color;",
    "  let v = c.match(/color\\(srgb ([-0-9.e]+) ([-0-9.e]+) ([-0-9.e]+)/); if (v) return v.slice(1, 4).map(x => +x * 255);",
    "  return c.match(/[0-9.]+/g).slice(0, 3).map(Number); };",
    "const lum = c => { const [r, g, b] = c.map(v => { v /= 255;",
    "  return v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4; });",
    "  return 0.2126 * r + 0.7152 * g + 0.0722 * b; };",
    "const ratio = (a, b) => { const [x, y] = [lum(rgb(a)), lum(rgb(b))]; return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05); };",
    "const r = {}; for (const s of ['uptodate', 'outdated', 'errored', 'running']) {",
    "  r[s] = ratio(`var(--tb-status-${s})`, `var(--tb-status-${s}-text)`);",
    "  r[s + '_border'] = ratio(`var(--tb-status-${s}-border)`, 'var(--tb-canvas-bg)'); }",
    "r.edge = ratio('var(--tb-edge)', 'var(--tb-canvas-bg)'); r.edge_running = ratio('var(--tb-edge-running)', 'var(--tb-canvas-bg)');",
    "r.focus_ring = ratio('var(--tb-focus-ring)', 'var(--tb-canvas-bg)');",
    "probe.remove(); return r; })()"
  )
  for (i in seq_len(nrow(themes))) {
    name <- themes$name[i]
    app <- local_board_app(dir, paste0("theme-", i), c(
      sprintf("options(targetsboard.theme = '%s')", name),
      "targetsboard::tar_board_app()"
    ))
    app$wait_for_js("document.querySelectorAll('.react-flow__node').length === 3")
    contrast_in(app)
    app$click(selector = ".react-flow__node[data-id='b']")
    app$wait_for_js("document.querySelector('.tb-node-toolbar button') !== null")
    modes <- if (themes$dark_only[i]) "dark" else c("light", "dark")
    expect_equal(app$get_js("document.querySelector('.tb-mode-button').offsetParent === null"), themes$dark_only[i])
    for (mode in modes) {
      app$run_js(sprintf("document.querySelector('bslib-input-dark-mode').setAttribute('mode', '%s')", mode))
      app$wait_for_js(sprintf("document.documentElement.dataset.bsTheme === '%s'", mode))
      wait_for_widget_mode(app, mode)
      wait_for_settled(app)
      got <- app$get_js(contrast_js)
      label <- sprintf("%s, %s mode", name, mode)
      for (part in c("heading", "run_all", "refresh", "toolbar", "picker", "copy")) {
        expect_gte(got[[part]], 4.5, label = paste(label, part))
      }
      expect_gte(got$tab, 3, label = paste(label, "inactive tab")) # bold, large-ish
      if (themes$kind[i] != "board") { # the board's own: its look, from before themes
        canvas <- app$get_js(canvas_js)
        for (status in c("uptodate", "outdated", "errored", "running")) {
          expect_gte(canvas[[status]], 4.5, label = paste(label, status, "target's label"))
        }
        for (mark in c(paste0(c("uptodate", "outdated", "errored", "running"), "_border"), "edge", "edge_running", "focus_ring")) {
          expect_gte(canvas[[mark]], 3, label = paste(label, mark, "on the canvas"))
        }
      }
      if (!themes$dark_only[i]) { # else hidden
        expect_gte(got$switch, 3, label = paste(label, "dark mode button")) # an icon
      }
      board_canvas <- if (mode == "light") "rgb(240, 229, 215)" else "rgb(20, 20, 20)"
      if (themes$kind[i] == "board") {
        expect_equal(got$canvas, board_canvas, label = paste(label, "canvas"))
      } else {
        expect_false(identical(got$canvas, board_canvas), label = paste(label, "canvas is its own"))
      }
    }
    app$stop()
  }
})

test_that("a theme of your own colours the board, first in the picker as Your theme (#614)", {
  dir <- local_pipeline(make = TRUE)
  app <- local_board_app(dir, "theme-custom", c(
    "options(targetsboard.theme = bslib::bs_theme(version = 5, primary = '#7b2cbf'))",
    "targetsboard::tar_board_app()"
  ))
  app$wait_for_js("document.querySelectorAll('.react-flow__node').length === 3")
  picker <- "document.querySelector('#theme-pick')"
  expect_equal(app$get_js(paste0(picker, ".value")), "Your theme")
  expect_equal(app$get_js(paste0(picker, ".options[0].value")), "Your theme")
  root <- "getComputedStyle(document.documentElement)"
  expect_equal(tolower(app$get_js(paste0(root, ".getPropertyValue('--bs-primary').trim()"))), "#7b2cbf")
  # The board's colours come from it, as a Bootswatch preset's.
  expect_true(nzchar(app$get_js(paste0(root, ".getPropertyValue('--tb-theme-canvas-bg').trim()"))))
  # Another theme, and back to yours.
  app$set_inputs(`theme-pick` = "Cosmo")
  app$wait_for_js(paste0(root, ".getPropertyValue('--bs-primary').trim().toLowerCase() !== '#7b2cbf'"))
  app$set_inputs(`theme-pick` = "Your theme")
  app$wait_for_js(paste0(root, ".getPropertyValue('--bs-primary').trim().toLowerCase() === '#7b2cbf'"))
})
