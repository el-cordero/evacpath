test_that("result summaries are compact and tolerant of missing optional layers", {
  result <- suppressMessages(do.call(run_evacpath, tiny_run_args()))
  summary <- evac_result_summary(result)

  expect_s3_class(summary, "evacpath_summary")
  expect_true(all(c("origin_count", "escape_point_count", "median_time_min") %in% names(summary)))
  expect_equal(nrow(as.data.frame(summary)), 1)
  expect_s3_class(summary(result), "evacpath_summary")
  expect_output(print(summary), "<evacpath_summary>")

  result$routes <- NULL
  result$unreachable_origins <- NULL
  expect_no_error(evac_result_summary(result))
})
