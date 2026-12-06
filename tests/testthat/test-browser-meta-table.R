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
