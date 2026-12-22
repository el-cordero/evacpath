test_that("output writer creates a manifest, summary, and metadata safely", {
  result <- suppressMessages(do.call(run_evacpath, tiny_run_args()))
  out <- tempfile("evacpath-output-")
  paths <- write_evac_outputs(result, out, prefix = "tiny")
  expect_true(all(file.exists(paths)))
  expect_true(file.exists(file.path(out, "tiny_manifest.csv")))
  expect_true(file.exists(file.path(out, "tiny_summary.csv")))
  expect_true(file.exists(file.path(out, "tiny_metadata.txt")))
  expect_error(write_evac_outputs(result, out, prefix = "tiny"), "already exists")
  expect_no_error(write_evac_outputs(result, out, prefix = "tiny", overwrite = TRUE))
  unlink(out, recursive = TRUE)
})

test_that("overwrite guard covers spatial layers, not only the manifest", {
  result <- suppressMessages(do.call(run_evacpath, tiny_run_args()))
  out <- tempfile("evacpath-output-")
  on.exit(unlink(out, recursive = TRUE), add = TRUE)
  args <- list(result, out, prefix = "tiny", write_manifest = FALSE,
    write_summary = FALSE, write_metadata = FALSE)
  do.call(write_evac_outputs, args)
  expect_error(do.call(write_evac_outputs, args), "Output file already exists: tiny_")
})
