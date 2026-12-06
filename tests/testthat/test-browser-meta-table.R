# The Metadata table (#607): 50 rows a page, a filter on every column, and
# filters that stay while the metadata changes.

test_that("the Metadata table filters every column, and a filter stays while the metadata changes", {
  dir <- local_chain_pipeline(8)
  targets::tar_make(reporter = "silent")
  app <- local_board_app(dir, "metafilter")
  app$click(selector = "a[data-value='tar_meta']")
  table <- "#board-meta-table"
  rows <- sprintf("document.querySelectorAll('%s .rt-tbody .rt-tr:not(.rt-tr-pad)').length", table)
  app$wait_for_js(sprintf("%s === 8", rows), timeout = preview_timeout)

  # A filter on every column shown; 50 rows a page (one page here, so no
  # page controls).
  shown <- app$get_js(sprintf("document.querySelectorAll('%s .rt-thead .rt-tr:first-child .rt-th').length", table))
  filters <- app$get_js(sprintf("document.querySelectorAll('%s .rt-filter').length", table))
  expect_equal(filters, shown)
  expect_equal(app$get_js(sprintf("Reactable.getState('%s').pageSize", sub("#", "", table))), 50)
  expect_equal(app$get_js(sprintf("document.querySelector('%s input[aria-label^=\"Filter seconds\"]').placeholder", table)), "\u2265 s")
  expect_equal(app$get_js(sprintf("document.querySelector('%s input[aria-label^=\"Filter bytes\"]').placeholder", table)), "\u2265 MB")

  # Typed as a person does: React's own input event.
  type_filter <- function(label, value) {
    app$run_js(sprintf(
      "const i = document.querySelector('%s input[aria-label^=\"Filter %s\"]');
       Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set.call(i, '%s');
       i.dispatchEvent(new Event('input', {bubbles: true}));",
      table, label, value
    ))
  }
  # Seconds as at least: none of these took an hour.
  type_filter("seconds", "3600")
  app$wait_for_js(sprintf("%s === 0", rows))
  type_filter("seconds", "")
  app$wait_for_js(sprintf("%s === 8", rows))

  type_filter("name", "t3")
  app$wait_for_js(sprintf("%s === 1", rows))

  # The metadata changes, as during a run: the table takes the new rows in
  # place, and the filter stays, still applied.
  targets::tar_invalidate(names = "t7")
  app$wait_for_js(sprintf("Reactable.getState('%s').data.length === 7", sub("#", "", table)), timeout = preview_timeout)
  expect_equal(app$get_js(sprintf("document.querySelector('%s input[aria-label^=\"Filter name\"]').value", table)), "t3")
  expect_equal(app$get_js(rows), 1)
  expect_equal(app$get_js(sprintf("Reactable.getState('%s').filters[0].value", sub("#", "", table))), "t3")
})

test_that("the Metadata table keeps its sort and page while the metadata changes", {
  dir <- local_chain_pipeline(60)
  targets::tar_make(reporter = "silent")
  app <- local_board_app(dir, "metapage")
  app$click(selector = "a[data-value='tar_meta']")
  id <- "board-meta-table"
  app$wait_for_js(sprintf("(() => { try { return Reactable.getState('%s').data.length === 60; } catch (e) { return false; } })()", id),
                  timeout = preview_timeout)
  # Sorted by name, ascending, and on page 2 of 2 (50 rows a page), by
  # clicking as a person does: reactable 0.4 has no JS API for either.
  app$run_js(paste0(
    "[...document.querySelectorAll('#", id, " .rt-thead .rt-th')]",
    ".find((h) => h.innerText.trim() === 'name').querySelector('.rt-sort-header, .rt-th-content').click()"
  ))
  app$wait_for_js(sprintf("Reactable.getState('%s').sorted[0].id === 'name'", id))
  app$run_js(sprintf("document.querySelector('#%s .rt-next-button').click()", id))
  app$wait_for_js(sprintf("Reactable.getState('%s').pageIndex === 1", id))
  # And the server knows it (getReactableState()), before the metadata
  # changes (#621): the browser's page reaches it a moment later.
  app$wait_for_value(input = paste0(id, "__reactable__page"), ignore = list(NULL, 1L, 1))

  targets::tar_invalidate(names = "t30")
  app$wait_for_js(sprintf("Reactable.getState('%s').data.length === 59", id), timeout = preview_timeout)
  state <- app$get_js(sprintf("(() => { const s = Reactable.getState('%s'); return {page: s.pageIndex, sorted: s.sorted}; })()", id))
  expect_equal(state$page, 1)
  expect_equal(state$sorted[[1]]$id, "name")
  expect_false(isTRUE(state$sorted[[1]]$desc)) # ascending
})
