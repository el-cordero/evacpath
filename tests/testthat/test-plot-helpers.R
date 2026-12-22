test_that("plot helpers run on a tiny modeled result", {
  result <- suppressMessages(do.call(run_evacpath, tiny_run_args()))
  comparison <- suppressMessages(do.call(
    compare_evac_scenarios,
    c(list(scenarios = list(baseline = list()), quiet = TRUE), tiny_run_args())
  ))
  file <- tempfile(fileext = ".pdf")
  grDevices::pdf(file)
  on.exit(grDevices::dev.off(), add = TRUE)

  expect_no_error(plot_evac_inputs(result))
  expect_no_error(plot_evac_time(result))
  expect_no_error(plot_evac_scenarios(comparison))
  bottlenecks <- map_evac_bottlenecks(
    routes = tiny_sf_routes(),
    template = tiny_evac_inputs()$dem,
    quantile_threshold = 0.5
  )
  expect_no_error(plot_evac_bottlenecks(bottlenecks))
})
