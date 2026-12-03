# How the board previews a gt table: as the table itself.
tar_board_preview.gt_tbl <- function(x, target, ...) {
  htmltools::div(htmltools::HTML(gt::as_raw_html(x)))
}
