test_that("input checks identify common preflight problems", {
  x <- tiny_evac_inputs()
  checks <- check_evac_inputs(x$hazard, x$roads, x$dem, walking_speed_mps = 1)
  expect_true(all(c("check", "status", "severity", "message", "suggested_fix") %in% names(checks)))
  expect_true(any(checks$status == "pass"))

  invalid <- check_evac_inputs(x$hazard, x$roads, x$dem, walking_speed_mps = -1)
  expect_true(any(invalid$check == "walking_speed" & invalid$status == "fail"))
})
