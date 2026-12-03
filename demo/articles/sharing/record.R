# "Sharing a board"'s image (#434, article 7): the airquality example,
# built, exported with tar_board_export(), and the page opened in a
# browser in dark mode with ozone_plot's pane showing. A still, not a GIF.
# Run from the package folder with the branch installed:
#   Rscript demo/articles/sharing/record.R
# Writes demo/articles/sharing/build/sharing.png.
OUT <- file.path("demo", "articles", "sharing", "build")
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)
OUT <- normalizePath(OUT, winslash = "/")

dir <- file.path(tempdir(), "sharing")
unlink(dir, recursive = TRUE)
dir.create(dir)
file.copy(system.file("examples", "pipelines", "targets_airquality.R", package = "targetsboard"), file.path(dir, "_targets.R"))
page <- callr::r(function(dir) {
  setwd(dir)
  targets::tar_make(reporter = "silent")
  normalizePath(targetsboard::tar_board_export("board.html"), winslash = "/")
}, list(dir = dir))
cat("page:", round(file.size(page) / 1e6, 2), "MB\n")

b <- chromote::ChromoteSession$new(width = 1280, height = 720)
b$Emulation$setDeviceMetricsOverride(width = 1280, height = 720, deviceScaleFactor = 2, mobile = FALSE)
b$Emulation$setEmulatedMedia(features = list(list(name = "prefers-color-scheme", value = "dark")))
until <- function(cond, timeout = 30) {
  end <- Sys.time() + timeout
  while (Sys.time() < end) {
    if (isTRUE(b$Runtime$evaluate(cond)$result$value)) return(invisible(TRUE))
    Sys.sleep(0.2)
  }
  stop("timed out: ", cond)
}
b$Page$navigate(paste0("file:///", page))
until("document.querySelectorAll('.react-flow__node').length >= 19")
Sys.sleep(1.5)
b$Runtime$evaluate("document.querySelector(\".react-flow__node[data-id='ozone_plot']\").dispatchEvent(new MouseEvent('click', {bubbles: true}))")
until("!!document.querySelector('img') && [...document.querySelectorAll('img')].every(i => i.complete)")
Sys.sleep(1.5)
shot <- b$Page$captureScreenshot(format = "png")
writeBin(jsonlite::base64_dec(shot$data), file.path(OUT, "sharing.png"))
b$close()
