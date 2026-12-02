# The R code the board writes for the author's console: shared bits of the
# *_code() builders (problem.R, mod_console.R, branch_inputs.R, ...), so a
# name, a script or a store is written the same way everywhere (#400).

# One name as R code: a, or `my target` when it isn't syntactic.
name_code <- function(name) {
  if (!nzchar(name)) return("``")
  deparse(as.symbol(name), backtick = TRUE)
}

# Target names as tidyselect takes them: a, or c(a, `my target`).
names_code <- function(names) {
  symbols <- vapply(names, name_code, character(1), USE.NAMES = FALSE)
  if (length(symbols) == 1) symbols else paste0("c(", paste(symbols, collapse = ", "), ")")
}

# The arguments that point targets at the board's script and store: only
# when they aren't targets' defaults, which the console would use anyway.
script_arg <- function(script) {
  if (!is.null(script) && !identical(script, "_targets.R")) paste0("script = ", deparse(script))
}
store_arg <- function(store) {
  if (!is.null(store) && !identical(store, "_targets")) paste0("store = ", deparse(store))
}

# The script and store paths are relative to the board's folder, and so are
# the paths in the pipeline itself.
folder_comment <- function(dir) {
  if (!is.null(dir)) paste0("# Run from ", dir, ", the board's folder.\n")
}

# R code that reads a value in the author's console: `branches`, code such
# as "branches = 2", or NULL.
read_code <- function(name, store = NULL, branches = NULL) {
  paste0("targets::tar_read(", paste(c(name, branches, store_arg(store)), collapse = ", "), ")")
}
