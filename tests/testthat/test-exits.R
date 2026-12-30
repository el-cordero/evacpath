# Exits supplied by the user, and exits that no route can reach.

exit_crs <- "EPSG:32620"

# A straight road along x across a 200 m wide hazard zone (x = 0 to 200), on flat
# 5 m cells. The road leaves the zone at x = 0 and x = 200.
exit_inputs <- function() {
  dem <- terra::rast(xmin = -50, xmax = 250, ymin = -25, ymax = 25, resolution = 5, crs = exit_crs)
  terra::values(dem) <- 1
  list(
    dem = dem,
    hazard = terra::as.polygons(terra::ext(0, 200, -25, 25), crs = exit_crs),
    road = terra::vect(matrix(c(-50, 2, 250, 2), ncol = 2, byrow = TRUE), type = "lines", crs = exit_crs)
  )
}
exit_pt <- function(x, y = 2, crs = exit_crs, ...) {
  terra::vect(data.frame(x = x, y = y, ...), geom = c("x", "y"), crs = crs)
}
exit_run <- function(dem = exit_inputs()$dem, ...) {
  x <- exit_inputs()
  suppressMessages(run_evacpath(
    hazard_zone = x$hazard, roads = x$road, dem = dem, grid_resolution = 20,
    road_buffer_m = 6, escape_buffer_m = 6, ...
  ))
}
exit_values <- function(result) {
  v <- terra::values(result$distance_points)
  v[v$type == "road", ]
}

test_that("supplied exits replace the exits found automatically", {
  automatic <- exit_run()
  expect_equal(sort(terra::crds(automatic$escape_points)[, 1]), c(0, 200))
  expect_false(automatic$parameters$escape_points_supplied)
  expect_equal(nrow(automatic$unusable_escape_points), 0)

  one <- exit_run(escape_points = exit_pt(200, name = "East Road"))
  v <- exit_values(one)
  expect_true(one$parameters$escape_points_supplied)
  expect_equal(one$escape_points$name, "East Road")
  expect_true(all(v$reachable))
  expect_equal(unique(v$destination_id), 1L)
  # With the west exit gone, walks that used it get longer.
  expect_gt(max(v$distance), max(exit_values(automatic)$distance))
  expect_output(print(one), "escape_points (supplied)", fixed = TRUE)
})

test_that("passing back a run's own exits reproduces that run", {
  automatic <- exit_run()
  again <- exit_run(escape_points = automatic$escape_points)
  expect_equal(exit_values(again), exit_values(automatic))
})

test_that("supplied exits are read from files, projected and cleaned", {
  exits <- exit_pt(c(0, 200, 200), name = c("a", "b", "b again"))
  file <- tempfile(fileext = ".gpkg")
  on.exit(unlink(file))
  terra::writeVector(terra::project(exits, "EPSG:4326"), file)
  from_file <- exit_run(escape_points = file)
  expect_equal(terra::crds(from_file$escape_points)[, 1], c(0, 200), tolerance = 1e-5, ignore_attr = TRUE)
  expect_equal(max(exit_values(from_file)$time_min), max(exit_values(exit_run())$time_min))

  expect_equal(nrow(exit_run(escape_points = exits)$escape_points), 2)
  expect_equal(nrow(exit_run(escape_points = sf::st_as_sf(exits))$escape_points), 2)
  with_empty <- sf::st_sf(id = 1:2, geometry = sf::st_sfc(
    sf::st_point(), sf::st_point(c(200, 2)), crs = exit_crs))
  expect_equal(exit_run(escape_points = with_empty)$escape_points$id, 2)
})

test_that("supplied exits that are not points, or have no CRS, are refused", {
  expect_error(exit_run(escape_points = exit_inputs()$road), "must be a point")
  expect_error(exit_run(escape_points = exit_inputs()$dem), "must be a point")
  expect_error(exit_run(escape_points = exit_pt(200, crs = "")), "coordinate reference system")
})

test_that("exits beyond a clipped elevation raster are reported", {
  dem <- exit_inputs()$dem
  # Clipped at the zone edge on the west; 10 m short of it on the east.
  half <- terra::crop(dem, terra::ext(-50, 190, -25, 25))
  expect_warning(result <- exit_run(dem = half), "1 of 2 exits cannot be reached")
  expect_equal(terra::crds(result$unusable_escape_points)[, 1], 200, ignore_attr = TRUE)
  expect_true(all(exit_values(result)$destination_id ==
    which(terra::crds(result$escape_points)[, 1] == 0)))
  expect_output(print(result), "1 exits not on a walkable cell", fixed = TRUE)

  # Same extent, but no values within 10 m of the zone edge.
  hollow <- dem
  hollow[terra::xFromCell(dem, seq_len(terra::ncell(dem))) < 10 |
    terra::xFromCell(dem, seq_len(terra::ncell(dem))) > 190] <- NA
  expect_warning(
    expect_warning(none <- exit_run(dem = hollow), "None of the 2 exits can be reached"),
    "No finite least-cost paths"
  )
  expect_equal(nrow(none$unusable_escape_points), 2)
  expect_false(any(exit_values(none)$reachable))
})
