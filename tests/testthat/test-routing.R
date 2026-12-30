# Known-answer tests for routing and time. Surfaces are built so that the right
# route, exit and time can be worked out by hand.

routing_crs <- "EPSG:32620"
routing_pt <- function(x, y) {
  terra::vect(data.frame(x = x, y = y), geom = c("x", "y"), crs = routing_crs)
}
# One row of 2 m cells along x, elevation given by f(x).
routing_line_dem <- function(xmin, xmax, f) {
  dem <- terra::rast(nrows = 1, ncols = (xmax - xmin) / 2, xmin = xmin, xmax = xmax,
    ymin = 0, ymax = 2, crs = routing_crs)
  terra::values(dem) <- f(terra::xFromCol(dem, seq_len(terra::ncol(dem))))
  dem
}
routing_cs <- function(dem, ...) suppressMessages(make_conductance_surface(dem, ...))
tobler_factor <- function(slope) exp(-3.5 * abs(slope + 0.05)) / exp(-3.5 * 0.05)

test_that("on flat ground both time methods give length divided by speed", {
  cs <- routing_cs(routing_line_dem(0, 202, function(x) rep(5, length(x))), lcp_neighbours = 8)
  out <- terra::values(calc_min_distance_to_safety(cs, routing_pt(1, 1), routing_pt(201, 1),
    include_destinations = FALSE))
  expect_equal(out$distance, 200)
  expect_equal(out$time_min, 200 / 1.22 / 60, tolerance = 1e-8)
  expect_equal(out$time_constant_min, out$time_slope_adjusted_min, tolerance = 1e-8)
})

test_that("a climb slows the walker as Tobler's function predicts", {
  cs <- routing_cs(routing_line_dem(0, 202, function(x) 0.15 * x), lcp_neighbours = 8)
  up <- terra::values(calc_min_distance_to_safety(cs, routing_pt(1, 1), routing_pt(201, 1),
    include_destinations = FALSE))
  down <- terra::values(calc_min_distance_to_safety(cs, routing_pt(201, 1), routing_pt(1, 1),
    include_destinations = FALSE))
  expect_equal(up$time_min, 200 / (1.22 * tobler_factor(0.15)) / 60, tolerance = 1e-8)
  expect_equal(down$time_min, 200 / (1.22 * tobler_factor(-0.15)) / 60, tolerance = 1e-8)
  expect_equal(up$time_constant_min, 200 / 1.22 / 60, tolerance = 1e-8)
})

test_that("walking speed is the level-ground speed and scales slope-adjusted time", {
  cs <- routing_cs(routing_line_dem(0, 202, function(x) 0.10 * x), lcp_neighbours = 8)
  t1 <- terra::values(calc_min_distance_to_safety(cs, routing_pt(1, 1), routing_pt(201, 1),
    include_destinations = FALSE, walking_speed_mps = 1.22))$time_min
  t2 <- terra::values(calc_min_distance_to_safety(cs, routing_pt(1, 1), routing_pt(201, 1),
    include_destinations = FALSE, walking_speed_mps = 0.61))$time_min
  expect_equal(t2 / t1, 2, tolerance = 1e-10)
})

test_that("the fastest exit is chosen, not the nearest", {
  # From x = 1: exit A is 100 m up a 20% hill, exit B is 150 m away on the flat.
  cs <- routing_cs(routing_line_dem(-150, 102, function(x) ifelse(x > 0, 0.20 * x, 0)),
    lcp_neighbours = 8)
  exits <- rbind(routing_pt(101, 1), routing_pt(-149, 1))
  fast <- terra::values(calc_min_distance_to_safety(cs, routing_pt(1, 1), exits,
    include_destinations = FALSE))
  near <- terra::values(calc_min_distance_to_safety(cs, routing_pt(1, 1), exits,
    include_destinations = FALSE, time_method = "constant_speed"))
  expect_equal(fast$destination_id, 2L)
  expect_equal(fast$time_min, 150 / 1.22 / 60, tolerance = 1e-8)
  expect_equal(near$destination_id, 1L)
  expect_equal(near$distance, 100)
})

test_that("path costs match leastcostpath's own accumulated cost", {
  dem <- terra::rast(nrows = 7, ncols = 7, xmin = 0, xmax = 7, ymin = 0, ymax = 7,
    vals = rep(seq_len(7), each = 7), crs = "EPSG:3857")
  cs <- routing_cs(dem)
  origin <- terra::vect(data.frame(x = 0.5, y = 0.5), geom = c("x", "y"), crs = "EPSG:3857")
  dest <- terra::vect(data.frame(x = c(6.5, 5.5, 3.5), y = c(6.5, 2.5, 4.5)),
    geom = c("x", "y"), crs = "EPSG:3857")
  reference <- suppressMessages(leastcostpath::create_lcp(cs, origin, dest, cost_distance = TRUE))
  paths <- suppressMessages(leastcostpath::create_lcp(cs, origin, dest))
  ours <- evacpath:::.path_costs(cs, evacpath:::.path_cells(paths, leastcostpath::rasterise(cs)))
  expect_equal(ours, as.numeric(reference$cost), tolerance = 1e-10)
})

test_that("unreachable origins are kept, flagged and mapped with no time", {
  dem <- terra::rast(nrows = 3, ncols = 20, xmin = 0, xmax = 40, ymin = 0, ymax = 6, crs = routing_crs)
  v <- rep(NA_real_, terra::ncell(dem))
  v[terra::cellFromRowCol(dem, 2, 1:12)] <- 0
  v[terra::cellFromRowCol(dem, 2, 15:20)] <- 0
  terra::values(dem) <- v
  cs <- routing_cs(dem, lcp_neighbours = 8)
  origins <- rbind(routing_pt(3, 3), routing_pt(35, 3))
  expect_warning(
    pts <- calc_min_distance_to_safety(cs, origins, routing_pt(23, 3)),
    "1 of 2 origins could not reach any exit"
  )
  values <- terra::values(pts)
  expect_equal(nrow(values), 3)
  expect_equal(values$reachable[values$type == "road"], c(TRUE, FALSE))
  expect_true(is.na(values$time_min[2]))
  polygons <- make_evac_polygons(pts)
  expect_equal(sum(is.na(polygons$EvacTimeAvg)), 1)
})

test_that("an origin on an exit has zero time", {
  cs <- routing_cs(routing_line_dem(0, 40, function(x) rep(0, length(x))), lcp_neighbours = 8)
  out <- terra::values(calc_min_distance_to_safety(cs, routing_pt(21, 1),
    rbind(routing_pt(39, 1), routing_pt(21, 1)), include_destinations = FALSE))
  expect_true(out$reachable)
  expect_equal(out$time_min, 0)
  expect_equal(out$destination_id, 2L)
})

test_that("exit ids refer to the caller's rows after out-of-extent exits are cropped", {
  cs <- routing_cs(routing_line_dem(0, 40, function(x) rep(0, length(x))), lcp_neighbours = 8)
  exits <- rbind(routing_pt(500, 1), routing_pt(39, 1))
  expect_warning(
    out <- terra::values(calc_min_distance_to_safety(cs, routing_pt(1, 1), exits,
      include_destinations = FALSE)),
    "1 of 2 exits cannot be reached"
  )
  expect_equal(out$destination_id, 2L)
})

test_that("16-neighbour steps cannot jump between unconnected roads", {
  # Roads in rows 2 and 4 of 5 m cells, separated by an empty row 3.
  dem <- terra::rast(nrows = 5, ncols = 30, xmin = 0, xmax = 150, ymin = 0, ymax = 25, crs = routing_crs)
  v <- rep(NA_real_, terra::ncell(dem))
  v[terra::cellFromRowCol(dem, 2, 1:30)] <- 0
  v[terra::cellFromRowCol(dem, 4, 1:30)] <- 0
  terra::values(dem) <- v
  o <- routing_pt(terra::xFromCol(dem, 3), terra::yFromRow(dem, 2))
  e <- routing_pt(terra::xFromCol(dem, 28), terra::yFromRow(dem, 4))
  blocked <- suppressWarnings(calc_min_distance_to_safety(routing_cs(dem), o, e,
    include_destinations = FALSE))
  jumping <- calc_min_distance_to_safety(routing_cs(dem, block_gap_jumps = FALSE), o, e,
    include_destinations = FALSE)
  expect_false(terra::values(blocked)$reachable)
  expect_true(terra::values(jumping)$reachable)
})

test_that("blocking gap jumps keeps long steps along a connected road", {
  # A diagonal road one cell wide: 16-neighbour steps along it stay available.
  dem <- terra::rast(nrows = 12, ncols = 12, xmin = 0, xmax = 60, ymin = 0, ymax = 60, crs = routing_crs)
  v <- rep(NA_real_, terra::ncell(dem))
  v[terra::cellFromRowCol(dem, 1:12, 1:12)] <- 0
  v[terra::cellFromRowCol(dem, 1:11, 2:12)] <- 0
  terra::values(dem) <- v
  o <- routing_pt(terra::xFromCol(dem, 1), terra::yFromRow(dem, 1))
  e <- routing_pt(terra::xFromCol(dem, 12), terra::yFromRow(dem, 12))
  d16 <- terra::values(calc_min_distance_to_safety(routing_cs(dem), o, e, include_destinations = FALSE))$distance
  d16_raw <- terra::values(calc_min_distance_to_safety(routing_cs(dem, block_gap_jumps = FALSE), o, e,
    include_destinations = FALSE))$distance
  expect_equal(d16, d16_raw)
})

test_that("run_evacpath reports unreachable origins without keep_routes", {
  result <- suppressMessages(do.call(run_evacpath, tiny_run_args()))
  expect_s4_class(result$unreachable_origins, "SpatVector")
  expect_equal(result$parameters$time_method, "slope_adjusted")
  expect_true(all(c("time_min", "reachable", "destination_id") %in% names(result$distance_points)))
  legacy <- suppressMessages(do.call(run_evacpath, c(tiny_run_args(), list(time_method = "constant_speed"))))
  expect_equal(legacy$parameters$time_method, "constant_speed")
})

test_that("inputs must share one projected CRS in meters", {
  x <- tiny_evac_inputs()
  lonlat_dem <- terra::rast(nrows = 5, ncols = 5, xmin = -66, xmax = -65.9, ymin = 18, ymax = 18.1,
    vals = 1, crs = "EPSG:4326")
  expect_error(prepare_evac_inputs(x$hazard, x$roads, terra::project(x$dem, "EPSG:4326")),
    "share one CRS")
  hazard_ll <- terra::as.polygons(lonlat_dem, dissolve = TRUE)
  roads_ll <- terra::vect(matrix(c(-66, 18.05, -65.9, 18.05), ncol = 2, byrow = TRUE),
    type = "lines", crs = "EPSG:4326")
  expect_error(prepare_evac_inputs(hazard_ll, roads_ll, lonlat_dem), "longitude/latitude")
})

test_that("find_escape_points returns each exit location once", {
  r <- terra::rast(nrows = 4, ncols = 4, xmin = 0, xmax = 4, ymin = 0, ymax = 4, vals = 1, crs = routing_crs)
  zone <- terra::as.polygons(r, dissolve = TRUE)
  # A road that crosses the boundary twice and runs along the top edge.
  roads <- terra::vect(matrix(c(-1, 2, 2, 2, 2, 4, 3, 4, 3, 5), ncol = 2, byrow = TRUE),
    type = "lines", crs = routing_crs)
  exits <- find_escape_points(zone, roads)
  expect_equal(anyDuplicated(terra::crds(exits)), 0L)
})
