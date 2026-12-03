# Branches by their inputs in a browser (#479, part 2): the Metadata table
# and search.

test_that("the Metadata table names a file branch by its file, and search finds its pattern by it", {
  dir <- local_pipeline()
  dir.create(file.path(dir, "posts"))
  writeLines("a", file.path(dir, "posts", "404.rmd"))
  writeLines("b", file.path(dir, "posts", "about.rmd"))
  writeLines(c(
    "library(targets)",
    "list(",
    "  tar_target(post_paths, c('posts/404.rmd', 'posts/about.rmd')),",
    "  tar_target(post_files, post_paths, pattern = map(post_paths), format = 'file'),",
    "  tar_target(post_fuse, toupper(post_files), pattern = map(post_files))",
    ")"
  ), file.path(dir, "_targets.R"))
  withr::with_dir(dir, targets::tar_make(reporter = "silent"))
  fuse <- withr::with_dir(dir, targets::tar_meta(post_fuse, children)$children[[1]])
  app <- local_board_app(dir, "branch_labels")
  app$wait_for_js("document.querySelectorAll('.react-flow__node').length === 3 && !!document.querySelector('[data-tb-search]')", timeout = 60000)

  # Metadata: the branch's row reads as its file, its hash name in the tooltip.
  app$run_js("Array.from(document.querySelectorAll('.nav-link')).find(a => a.innerText.trim() === 'Metadata').click()")
  cell <- sprintf("document.querySelector('.rt-td span[title=\"%s\"]')", fuse[[1]])
  app$wait_for_js(sprintf("%s !== null", cell), timeout = 30000)
  expect_equal(app$get_js(sprintf("%s.innerText", cell)), paste("post_fuse", intToUtf8(183L), "404.rmd"))

  # Search: a file name finds the pattern whose branch ran on it.
  box <- "document.getElementById(document.querySelector('[data-tb-search]').dataset.tbSearch).selectize"
  app$run_js(sprintf("{ const b = %s; b.focus(); b.$control_input.val('about').trigger('input'); }", box))
  hits <- sprintf("Array.from(%s.$dropdown_content[0].querySelectorAll('.tb-search-hit'), (h) => h.textContent).join('|')", box)
  app$wait_for_js(sprintf("%s.includes('branches')", hits), timeout = 20000)
  expect_match(app$get_js(hits), "post_fuse")
})
