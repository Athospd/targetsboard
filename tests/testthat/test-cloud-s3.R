# The cloud features against a real S3 API (#111, #131): a pipeline whose
# values and metadata live in a bucket. Opt-in: skipped unless TB_TEST_S3
# names an S3-compatible endpoint. Any local one works, for free and offline:
#
#   docker run -d --name tb-s3 -p 5000:5000 motoserver/moto
#   TB_TEST_S3=http://localhost:5000 NOT_CRAN=true Rscript -e 'devtools::test(filter = "cloud-s3")'
#
# (or `pip install "moto[server]"; moto_server`, without Docker). The keys
# below are fake: a local server takes any.

# A pipeline in its own bucket, built: values and metadata are uploaded.
local_s3_pipeline <- function(.env = parent.frame()) {
  endpoint <- Sys.getenv("TB_TEST_S3")
  skip_if(!nzchar(endpoint), "TB_TEST_S3 not set")
  skip_if_not_installed("paws.storage")
  withr::local_envvar(AWS_ACCESS_KEY_ID = "tb", AWS_SECRET_ACCESS_KEY = "tbsecret", AWS_REGION = "us-east-1", TAR_WARN = "false",
                      .local_envir = .env)
  bucket <- paste0("tb-test-", as.integer(Sys.time()), "-", sample.int(1e6, 1))
  s3 <- paws.storage::s3(config = list(endpoint = endpoint, s3_force_path_style = TRUE))
  s3$create_bucket(Bucket = bucket)
  withr::defer({
    for (key in vapply(s3$list_objects_v2(Bucket = bucket)$Contents, `[[`, "", "Key")) s3$delete_object(Bucket = bucket, Key = key)
    s3$delete_bucket(Bucket = bucket)
  }, envir = .env)
  dir <- withr::local_tempdir(.local_envir = .env)
  writeLines(c(
    "library(targets)",
    "tar_option_set(repository = 'aws', repository_meta = 'aws', resources = tar_resources(",
    sprintf("  aws = tar_resources_aws(bucket = '%s', prefix = 'board', endpoint = '%s', s3_force_path_style = TRUE)))", bucket, endpoint),
    "list(tar_target(a, 1:3), tar_target(b, sum(a)))"
  ), file.path(dir, "_targets.R"))
  withr::with_dir(dir, targets::tar_make(reporter = "silent"))
  list(dir = dir, bucket = bucket)
}

test_that("the poller finds the metadata's bucket", {
  p <- local_s3_pipeline()
  cloud <- poller_why(file.path(p$dir, "_targets.R"))$cloud
  expect_equal(cloud, list(repository = "aws", bucket = p$bucket, prefix = "board"))
})

test_that("Download metadata brings back the bucket's metadata", {
  p <- local_s3_pipeline()
  withr::local_dir(p$dir)
  unlink("_targets/meta", recursive = TRUE)
  download_cloud_meta("_targets.R")
  expect_setequal(intersect(c("a", "b"), targets::tar_meta()$name), c("a", "b"))
})

test_that("a value in the bucket downloads for the preview", {
  p <- local_s3_pipeline()
  withr::local_dir(p$dir)
  b <- preview_target("b", "_targets")
  expect_equal(b$repository, "aws")
  expect_true(preview_in_cloud(b))
  expect_equal(read_preview_value(b, "_targets"), 6L)
})

test_that("on the board: the cloud notice, and a value previewed once asked", {
  p <- local_s3_pipeline()
  app <- local_board_app(p$dir, "cloud-s3")
  app$wait_for_js("document.querySelector('.tb-cloud-meta') !== null", timeout = 30000)
  expect_match(app$get_text(".tb-cloud-meta"), paste("bucket", p$bucket), fixed = TRUE)
  app$wait_for_js("document.querySelector(\".react-flow__node[data-id='b']\") !== null", timeout = 30000)
  mouse_event(app, "b", "dblclick")
  app$wait_for_js("document.querySelector('.tb-preview-gate') !== null", timeout = preview_timeout)
  expect_match(app$get_text(".tb-preview-gate"), "stored in the cloud (aws)", fixed = TRUE)
  app$click(selector = ".tb-preview-gate button")
  app$wait_for_js("document.querySelector('.tb-preview-gate') === null", timeout = preview_timeout)
  expect_length(app$get_html(".tb-preview-download-error"), 0)
  expect_match(app$get_text(".tb-preview-pane"), "6", fixed = TRUE)
})
