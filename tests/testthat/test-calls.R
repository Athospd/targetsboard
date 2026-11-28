# One expression walker for the script readers (#259): run_maker(),
# sourced_paths(), cue_rules().

test_that("call_name() names a call's function, with or without its package", {
  expect_equal(call_name(quote(f(1))), "f")
  expect_equal(call_name(quote(pkg::f(1))), "f")
  expect_equal(call_name(quote(pkg:::f(1))), "f")
  expect_equal(call_name(quote(x[, 1])), "[")
  expect_equal(call_name(quote(function(x) x)), "function")
  # Calls of calls have no name of their own (#238).
  expect_equal(call_name(quote(f(a)(b))), "")
  expect_equal(call_name(quote(pkg::f(a)(b))), "")
  expect_equal(call_name(quote((function(x) x)(1))), "")
  expect_equal(call_name(quote(x)), "")
  expect_equal(call_name(1), "")
})

test_that("walk_calls() visits every call, depth first, past empty arguments", {
  seen <- character()
  walk_calls(expression(f(g(x[, 1]), x[1, ]), h()), function(call, name) seen <<- c(seen, name))
  expect_equal(seen, c("f", "g", "[", "[", "h"))
  seen <- character()
  walk_calls(expression(f(a)(g(b)), pkg::f(a)(b)), function(call, name) seen <<- c(seen, name))
  expect_equal(seen, c("", "g", ""))
  # The call itself comes to f, to read its arguments.
  args <- list()
  walk_calls(expression(plan(workers = 2)), function(call, name) args <<- c(args, list(call$workers)))
  expect_equal(args, list(2))
})

test_that("walk_calls() skips function bodies when asked", {
  exprs <- expression(f(), g <- function() h(), (function(x) i(x))(1))
  seen <- character()
  walk_calls(exprs, function(call, name) seen <<- c(seen, name))
  expect_equal(seen, c("f", "<-", "function", "h", "")) # a head, (function(x) i(x)), is not visited
  seen <- character()
  walk_calls(exprs, function(call, name) seen <<- c(seen, name), skip_functions = TRUE)
  expect_equal(seen, c("f", "<-", ""))
})

test_that("walk_calls() and call_name() are base R only, for the poller", {
  for (fun in list(call_name, walk_calls)) {
    env <- environment(fun)
    while (!identical(env, baseenv())) {
      expect_false(isNamespace(env))
      env <- parent.env(env)
    }
  }
})
