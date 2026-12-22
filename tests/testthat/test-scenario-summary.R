test_that("scenario helper standardizes and plots comparison metrics", {
  comparison <- suppressMessages(do.call(
    compare_evac_scenarios,
    c(list(scenarios = list(baseline = list()), quiet = TRUE), tiny_run_args())
  ))
  summary <- evac_scenario_summary(comparison)
  expect_s3_class(summary, "evac_scenario_summary")
  expect_true(all(c("scenario", "median_time_min", "origin_count") %in% names(summary)))
  expect_equal(nrow(as.data.frame(comparison)), 1)
})
