# Makes the judicial example's PDFs from decisions/*.txt: one PDF per
# fictitious decision, in pdfs/. The decision of 6238410-32.2023.8.13.0702
# is "scanned": its page is an image, with no text layer, as a scanned
# document is. Run from the package folder; needs png. The PDFs are
# committed, so the example doesn't need this script; it is here to remake
# them after a text changes.
#
#   Rscript inst/examples/pipelines/judicial/make_pdfs.R

dir <- "inst/examples/pipelines/judicial"
scanned <- "6238410-32.2023.8.13.0702"
out <- file.path(dir, "pdfs")
dir.create(out, showWarnings = FALSE)

# The decision's lines, wrapped to the page's width.
page_lines <- function(file) {
  text <- readLines(file, encoding = "UTF-8")
  unlist(lapply(text, function(line) if (nzchar(line)) strwrap(line, 88) else ""))
}

# Draws the lines on the current device, top to bottom.
draw_page <- function(lines) {
  graphics::par(mar = c(0, 0, 0, 0))
  graphics::plot.new()
  y <- seq(0.97, by = -0.0175, length.out = length(lines))
  graphics::text(0.04, y, lines, adj = c(0, 1), cex = 0.62, family = "sans")
}

for (file in list.files(file.path(dir, "decisions"), "[.]txt$", full.names = TRUE)) {
  cnj <- sub("[.]txt$", "", basename(file))
  lines <- iconv(page_lines(file), "UTF-8", "latin1")
  pdf_path <- file.path(out, paste0(cnj, ".pdf"))
  if (cnj == scanned) {
    # An image of the page, then a PDF that only holds that image.
    png_path <- tempfile(fileext = ".png")
    grDevices::png(png_path, width = 1275, height = 1650, res = 150)
    draw_page(enc2native(page_lines(file)))
    grDevices::dev.off()
    image <- png::readPNG(png_path)
    grDevices::pdf(pdf_path, width = 8.5, height = 11)
    graphics::par(mar = c(0, 0, 0, 0))
    graphics::plot.new()
    graphics::rasterImage(image, 0, 0, 1, 1)
    grDevices::dev.off()
  } else {
    grDevices::pdf(pdf_path, width = 8.5, height = 11, encoding = "ISOLatin1.enc")
    draw_page(lines)
    grDevices::dev.off()
  }
}
