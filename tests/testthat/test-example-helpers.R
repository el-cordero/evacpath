test_that("packaged example helpers find and load source data", {
  files <- evacpath_example_files()
  expect_named(files, c("dem", "roads", "inundation"))
  expect_true(all(file.exists(files)))

  inputs <- evacpath_example_inputs(prepare = FALSE)
  expect_true(inherits(inputs$dem, "SpatRaster"))
  expect_true(inherits(inputs$roads, "SpatVector"))
  expect_true(inherits(inputs$inundation, "SpatRaster"))
})

test_that("compact packaged example result has modeled outputs", {
  result <- suppressWarnings(evacpath_example_result(max_origins = 5, max_destinations = 5))
  expect_s3_class(result, "evacpath_result")
  expect_true(all(c("escape_points", "road_points", "distance_points", "time_grid") %in% names(result)))
  expect_s3_class(evac_result_summary(result), "evacpath_summary")
})
