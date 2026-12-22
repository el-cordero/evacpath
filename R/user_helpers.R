#' Summarize a modeled evacuation result
#'
#' Creates a one-row summary of the modeled distance-to-safety and modeled
#' evacuation-time outputs returned by [run_evacpath()]. Missing optional layers
#' are represented by `NA` rather than causing an error.
#'
#' @param result An object returned by [run_evacpath()].
#' @return A one-row data frame with class `evacpath_summary`.
#' @examples
#' dem <- terra::rast(nrows = 7, ncols = 7, xmin = 0, xmax = 7, ymin = 0, ymax = 7,
#'   vals = 1, crs = "EPSG:3857")
#' hazard <- terra::as.polygons(terra::crop(dem, terra::ext(1, 6, 1, 6)), dissolve = TRUE)
#' roads <- terra::vect(matrix(c(0, 3.5, 7, 3.5), ncol = 2, byrow = TRUE),
#'   type = "lines", crs = "EPSG:3857")
#' result <- run_evacpath(hazard, roads, dem, grid_resolution = 1,
#'   road_buffer_m = 0.2, escape_buffer_m = 0.3, final_road_buffer_m = 0.2,
#'   max_origins = 2, max_destinations = 2, seed = 1)
#' evac_result_summary(result)
#' @export
evac_result_summary <- function(result) {
  if (!inherits(result, "evacpath_result")) {
    stop("`result` must be an object returned by `run_evacpath()`.", call. = FALSE)
  }
  parameters <- .or_null(result$parameters, list())
  distances <- .result_distances(result$distance_points)
  speed <- .result_number(parameters$walking_speed_mps)
  times <- .result_times(result$distance_points, speed)
  hazard_area <- if (inherits(result$hazard_zone, "SpatVector")) {
    sum(terra::expanse(result$hazard_zone, unit = "m"), na.rm = TRUE)
  } else NA_real_

  out <- data.frame(
    region_name = .result_character(result$region_name),
    target_crs = .result_character(result$target_crs),
    hazard_area = hazard_area,
    hazard_area_units = "m2",
    road_feature_count = .result_nrow(result$roads),
    origin_count = .result_nrow(result$road_points),
    escape_point_count = .result_nrow(result$escape_points),
    reachable_origin_count = length(distances),
    unreachable_origin_count = .result_nrow(result$unreachable_origins),
    min_distance_m = .result_stat(distances, min),
    median_distance_m = .result_stat(distances, stats::median),
    mean_distance_m = .result_stat(distances, mean),
    max_distance_m = .result_stat(distances, max),
    min_time_min = .result_stat(times, min),
    median_time_min = .result_stat(times, stats::median),
    mean_time_min = .result_stat(times, mean),
    max_time_min = .result_stat(times, max),
    walking_speed_mps = speed,
    time_method = .result_character(parameters$time_method),
    clip_mode = .result_character(parameters$clip_mode),
    grid_resolution = .result_number(parameters$grid_resolution),
    road_buffer_m = .result_number(parameters$road_buffer_m),
    escape_buffer_m = .result_number(parameters$escape_buffer_m),
    final_road_buffer_m = .result_number(parameters$final_road_buffer_m),
    lcp_cost_function = .result_lcp_value(parameters$lcp_cost_function),
    lcp_neighbours = .result_lcp_value(parameters$lcp_neighbours),
    lcp_crit_slope = .result_number(parameters$lcp_crit_slope),
    lcp_max_slope = .result_number(parameters$lcp_max_slope),
    keep_routes = isTRUE(parameters$keep_routes),
    stringsAsFactors = FALSE
  )
  class(out) <- c("evacpath_summary", "data.frame")
  out
}

#' @export
summary.evacpath_result <- function(object, ...) evac_result_summary(object)

#' @export
as.data.frame.evacpath_summary <- function(x, ...) {
  class(x) <- "data.frame"
  x
}

#' @export
print.evacpath_summary <- function(x, ...) {
  cat("<evacpath_summary>\n")
  cat("Region: ", ifelse(is.na(x$region_name), "<unspecified>", x$region_name), "\n", sep = "")
  cat("Origins: ", x$origin_count, "\n", sep = "")
  cat("Candidate safety exits: ", x$escape_point_count, "\n", sep = "")
  cat("Reachable origins: ", x$reachable_origin_count, "\n", sep = "")
  cat("Median modeled time: ", .format_metric(x$median_time_min, " min"), "\n", sep = "")
  cat("Max modeled time: ", .format_metric(x$max_time_min, " min"), "\n", sep = "")
  cat("Walking speed: ", .format_metric(x$walking_speed_mps, " m/s"), "\n", sep = "")
  invisible(x)
}

.result_nrow <- function(x) if (inherits(x, c("SpatVector", "sf"))) nrow(x) else NA_integer_
.or_null <- function(x, y) if (is.null(x)) y else x
.result_number <- function(x) if (is.numeric(x) && length(x) == 1L && is.finite(x)) as.numeric(x) else NA_real_
.result_character <- function(x) if (is.null(x) || length(x) != 1L || is.na(x)) NA_character_ else as.character(x)
.result_lcp_value <- function(x) if (is.function(x)) "<function>" else if (is.matrix(x)) "<custom matrix>" else .result_character(x)
.result_stat <- function(x, fun) if (length(x) > 0L) fun(x, na.rm = TRUE) else NA_real_
.format_metric <- function(x, suffix) if (is.finite(x)) paste0(format(round(x, 2), trim = TRUE), suffix) else "NA"
# Routed times when present; constant-speed conversion for older results.
.result_times <- function(x, speed) {
  if (!inherits(x, "SpatVector")) return(numeric())
  values <- terra::values(x)
  if ("type" %in% names(values)) values <- values[values$type != "escape", , drop = FALSE]
  times <- if ("time_min" %in% names(values)) {
    suppressWarnings(as.numeric(values$time_min))
  } else if ("distance" %in% names(values) && is.finite(speed) && speed > 0) {
    calc_evac_time(suppressWarnings(as.numeric(values$distance)), speed)
  } else numeric()
  times[is.finite(times)]
}
.result_distances <- function(x) {
  if (!inherits(x, "SpatVector") || !"distance" %in% names(x)) return(numeric())
  values <- terra::values(x)
  if ("type" %in% names(values)) values <- values[values$type != "escape", , drop = FALSE]
  distances <- suppressWarnings(as.numeric(values$distance))
  distances[is.finite(distances)]
}

#' Locate packaged example files
#'
#' @return Named character vector containing paths to the packaged DEM, roads,
#'   and inundation raster.
#' @examples
#' evacpath_example_files()
#' @export
evacpath_example_files <- function() {
  files <- c(
    dem = system.file("extdata/dem.tif", package = "evacpath"),
    roads = system.file("extdata/rds.gpkg", package = "evacpath"),
    inundation = system.file("extdata/tsunami_inundation_depth.tif", package = "evacpath")
  )
  missing <- names(files)[!nzchar(files) | !file.exists(files)]
  if (length(missing) > 0L) stop("Packaged example files are unavailable: ", paste(missing, collapse = ", "), call. = FALSE)
  files
}

#' Load packaged example inputs
#'
#' @param target_crs Projected target CRS used when `prepare = TRUE`.
#' @param prepare Logical; prepare tsunami zones and clean the road layer.
#' @param ... Passed to [clean_roads()] when `prepare = TRUE`.
#' @return Named list containing files and loaded spatial inputs.
#' @examples
#' inputs <- evacpath_example_inputs(prepare = FALSE)
#' names(inputs)
#' @export
evacpath_example_inputs <- function(target_crs = "EPSG:32748", prepare = TRUE, ...) {
  files <- evacpath_example_files()
  out <- list(files = files, dem = terra::rast(files[["dem"]]), roads = terra::vect(files[["roads"]]), inundation = terra::rast(files[["inundation"]]), target_crs = target_crs)
  if (isTRUE(prepare)) {
    out$zones <- prepare_tsunami_zones(out$inundation, out$dem, target_crs = target_crs, as_polygon = TRUE, dissolve = TRUE)
    out$dem <- out$zones$dem
    out$roads <- clean_roads(out$roads, target_crs = target_crs, ...)
  }
  out
}

#' Run a compact packaged example
#'
#' @param max_origins Maximum sampled road origins.
#' @param max_destinations Maximum candidate safety exits.
#' @param seed Random seed.
#' @param walking_speed_mps Assumed walking speed used for modeled time conversion.
#' @param progress Logical; print route progress.
#' @param ... Additional arguments passed to [run_evacpath()].
#' @return An `evacpath_result`.
#' @examples
#' \donttest{
#' result <- evacpath_example_result(max_origins = 3, max_destinations = 3)
#' evac_result_summary(result)
#' }
#' @export
evacpath_example_result <- function(max_origins = 100, max_destinations = 25, seed = 23401, walking_speed_mps = 1.22, progress = FALSE, ...) {
  inputs <- evacpath_example_inputs()
  focus <- terra::ext(669000, 675000, 9223000, 9225000)
  hazard <- terra::crop(inputs$zones$hazard_zone, focus)
  escape <- terra::crop(inputs$zones$escape_zone, focus)
  dem <- terra::crop(inputs$dem, focus)
  roads <- terra::crop(inputs$roads, focus)
  run_evacpath(hazard_zone = hazard, escape_zone = escape, roads = roads, dem = dem,
    target_crs = inputs$target_crs, max_origins = max_origins,
    max_destinations = max_destinations, seed = seed,
    walking_speed_mps = walking_speed_mps, progress = progress, ...)
}

#' Check inputs before modeled evacuation analysis
#'
#' @param hazard_zone Hazard-zone polygon or supported spatial input.
#' @param roads Road/pathway line layer or supported spatial input.
#' @param dem Elevation raster or supported spatial input.
#' @param walking_speed_mps Positive modeled walking speed in meters per second.
#' @param road_buffer_m,escape_buffer_m,final_road_buffer_m Non-negative buffer distances.
#' @param grid_resolution Positive grid resolution or `NULL` for automatic resolution.
#' @param max_origins,max_destinations Positive integer sampling limits or `NULL`.
#' @return A data frame with check status, severity, message, and suggested fix.
#' @examples
#' dem <- terra::rast(nrows = 7, ncols = 7, xmin = 0, xmax = 7, ymin = 0, ymax = 7,
#'   vals = 1, crs = "EPSG:3857")
#' hazard <- terra::as.polygons(terra::crop(dem, terra::ext(1, 6, 1, 6)), dissolve = TRUE)
#' roads <- terra::vect(matrix(c(0, 3.5, 7, 3.5), ncol = 2, byrow = TRUE),
#'   type = "lines", crs = "EPSG:3857")
#' check_evac_inputs(hazard, roads, dem)
#' @export
check_evac_inputs <- function(hazard_zone, roads, dem, walking_speed_mps = 1.22, road_buffer_m = 2, escape_buffer_m = 5, final_road_buffer_m = 3, grid_resolution = NULL, max_origins = NULL, max_destinations = NULL) {
  rows <- list(); add <- function(check, pass, message, suggested_fix) rows[[length(rows) + 1L]] <<- data.frame(check = check, status = if (pass) "pass" else "fail", severity = if (pass) "info" else "error", message = message, suggested_fix = suggested_fix, stringsAsFactors = FALSE)
  read <- function(x) tryCatch(read_spatial(x), error = function(e) NULL)
  hazard <- read(hazard_zone); road_layer <- read(roads); elevation <- read(dem)
  add("hazard_zone", inherits(hazard, "SpatVector") && nrow(hazard) > 0L, "Hazard zone is present and non-empty.", "Supply a non-empty polygon hazard zone.")
  add("roads", inherits(road_layer, "SpatVector") && nrow(road_layer) > 0L, "Road layer is present and non-empty.", "Supply a non-empty line road/pathway layer.")
  add("dem", inherits(elevation, "SpatRaster"), "DEM is available.", "Supply a raster elevation model.")
  projected <- all(vapply(list(hazard, road_layer, elevation), function(x) inherits(x, c("SpatVector", "SpatRaster")) && nzchar(terra::crs(x)) && !terra::is.lonlat(x), logical(1)))
  add("projected_crs", projected, "Inputs use projected coordinate reference systems.", "Project all distance-modeling inputs to a CRS in meters.")
  overlap <- inherits(hazard, "SpatVector") && inherits(elevation, "SpatRaster") && any(terra::relate(hazard, terra::as.polygons(terra::ext(elevation), crs = terra::crs(elevation)), "intersects"))
  add("dem_overlap", overlap, "DEM overlaps the hazard zone.", "Use a DEM that covers the hazard zone.")
  add("walking_speed", is.numeric(walking_speed_mps) && length(walking_speed_mps) == 1L && is.finite(walking_speed_mps) && walking_speed_mps > 0, "Walking speed is positive.", "Use a positive walking speed in meters per second.")
  buffers <- c(road_buffer_m, escape_buffer_m, final_road_buffer_m)
  add("buffers", all(is.numeric(buffers) & is.finite(buffers) & buffers >= 0), "Buffer distances are non-negative.", "Use non-negative buffer distances.")
  add("grid_resolution", is.null(grid_resolution) || (is.numeric(grid_resolution) && all(is.finite(grid_resolution)) && all(grid_resolution > 0)), "Grid resolution is positive or automatic.", "Use a positive grid resolution or NULL.")
  limits <- c(max_origins, max_destinations)
  add("sampling_limits", all(vapply(limits, function(x) is.null(x) || (is.numeric(x) && length(x) == 1L && is.finite(x) && x > 0 && x == as.integer(x)), logical(1))), "Sampling limits are positive integers or NULL.", "Use positive integer limits or NULL.")
  do.call(rbind, rows)
}

#' Summarize evacuation scenarios
#' @param comparison An `evac_scenario_comparison` object.
#' @return A standardized scenario summary data frame.
#' @examples
#' dem <- terra::rast(nrows = 7, ncols = 7, xmin = 0, xmax = 7, ymin = 0, ymax = 7,
#'   vals = 1, crs = "EPSG:3857")
#' hazard <- terra::as.polygons(terra::crop(dem, terra::ext(1, 6, 1, 6)), dissolve = TRUE)
#' roads <- terra::vect(matrix(c(0, 3.5, 7, 3.5), ncol = 2, byrow = TRUE),
#'   type = "lines", crs = "EPSG:3857")
#' comparison <- compare_evac_scenarios(
#'   scenarios = list(baseline = list(), slower = list(walking_speed_mps = 0.9)),
#'   hazard_zone = hazard, roads = roads, dem = dem, grid_resolution = 1,
#'   road_buffer_m = 0.2, escape_buffer_m = 0.3, final_road_buffer_m = 0.2,
#'   max_origins = 1, max_destinations = 2, seed = 1
#' )
#' evac_scenario_summary(comparison)
#' @export
evac_scenario_summary <- function(comparison) {
  if (!inherits(comparison, "evac_scenario_comparison")) stop("`comparison` must be returned by `compare_evac_scenarios()`.", call. = FALSE)
  x <- comparison$summary
  results <- .or_null(comparison$results, list())
  metric_for <- function(scenario, field, default = NA) {
    result <- results[[scenario]]
    if (is.null(result)) return(default)
    if (field == "unreachable_origin_count") return(.result_nrow(result$unreachable_origins))
    if (field == "reachable_origin_count") {
      total <- .result_nrow(result$road_points); unreachable <- .result_nrow(result$unreachable_origins)
      return(if (is.finite(total) && is.finite(unreachable)) total - unreachable else total)
    }
    .or_null(.or_null(result$parameters, list())[[field]], default)
  }
  out <- data.frame(scenario = x$scenario, origin_count = x$n_origins, escape_point_count = x$n_destinations,
    reachable_origin_count = vapply(x$scenario, metric_for, numeric(1), field = "reachable_origin_count"), unreachable_origin_count = vapply(x$scenario, metric_for, numeric(1), field = "unreachable_origin_count"), min_time_min = x$min_evac_time,
    median_time_min = x$median_evac_time, mean_time_min = x$mean_evac_time, max_time_min = x$max_evac_time,
    walking_speed_mps = x$walking_speed_mps, time_method = x$time_method, lcp_cost_function = x$lcp_cost_function,
    lcp_neighbours = x$lcp_neighbours, lcp_crit_slope = vapply(x$scenario, metric_for, numeric(1), field = "lcp_crit_slope"), lcp_max_slope = vapply(x$scenario, metric_for, numeric(1), field = "lcp_max_slope"), clip_mode = vapply(x$scenario, metric_for, character(1), field = "clip_mode", default = NA_character_), notes = NA_character_, stringsAsFactors = FALSE)
  class(out) <- c("evac_scenario_summary", "data.frame"); out
}

#' @export
summary.evac_scenario_comparison <- function(object, ...) evac_scenario_summary(object)
#' @export
as.data.frame.evac_scenario_comparison <- function(x, ...) as.data.frame(evac_scenario_summary(x))

#' Plot modeled evacuation inputs
#' @param result An object returned by [run_evacpath()].
#' @param ... Passed to [terra::plot()].
#' @return The result, invisibly.
#' @examples
#' dem <- terra::rast(nrows = 7, ncols = 7, xmin = 0, xmax = 7, ymin = 0, ymax = 7,
#'   vals = 1, crs = "EPSG:3857")
#' hazard <- terra::as.polygons(terra::crop(dem, terra::ext(1, 6, 1, 6)), dissolve = TRUE)
#' roads <- terra::vect(matrix(c(0, 3.5, 7, 3.5), ncol = 2, byrow = TRUE),
#'   type = "lines", crs = "EPSG:3857")
#' result <- run_evacpath(hazard, roads, dem, grid_resolution = 1,
#'   road_buffer_m = 0.2, escape_buffer_m = 0.3, final_road_buffer_m = 0.2,
#'   max_origins = 2, max_destinations = 2, seed = 1)
#' plot_evac_inputs(result)
#' @export
plot_evac_inputs <- function(result, ...) {
  if (!inherits(result, "evacpath_result")) stop("`result` must be an `evacpath_result`.", call. = FALSE)
  background <- if (inherits(result$dem, "SpatRaster")) result$dem else result$hazard_zone
  terra::plot(background, ...)
  if (inherits(result$hazard_zone, "SpatVector")) terra::plot(result$hazard_zone, add = TRUE, col = "#E0631E8C", border = NA)
  if (inherits(result$roads, "SpatVector")) terra::plot(result$roads, add = TRUE, col = "#14243B", lwd = 0.7)
  if (inherits(result$road_points, "SpatVector")) terra::plot(result$road_points, add = TRUE, pch = 16, col = "#1F6FA8", cex = 0.5)
  if (inherits(result$escape_points, "SpatVector")) terra::plot(result$escape_points, add = TRUE, pch = 21, bg = "#4E9A2F", col = "white", cex = 0.8)
  invisible(result)
}

#' Plot modeled evacuation time
#'
#' Areas around origins that could not reach an exit are drawn in grey.
#' @param result An object returned by [run_evacpath()].
#' @param column Optional modeled-time column to plot.
#' @param ... Passed to [terra::plot()].
#' @return The result, invisibly.
#' @examples
#' dem <- terra::rast(nrows = 7, ncols = 7, xmin = 0, xmax = 7, ymin = 0, ymax = 7,
#'   vals = 1, crs = "EPSG:3857")
#' hazard <- terra::as.polygons(terra::crop(dem, terra::ext(1, 6, 1, 6)), dissolve = TRUE)
#' roads <- terra::vect(matrix(c(0, 3.5, 7, 3.5), ncol = 2, byrow = TRUE),
#'   type = "lines", crs = "EPSG:3857")
#' result <- run_evacpath(hazard, roads, dem, grid_resolution = 1,
#'   road_buffer_m = 0.2, escape_buffer_m = 0.3, final_road_buffer_m = 0.2,
#'   max_origins = 2, max_destinations = 2, seed = 1)
#' plot_evac_time(result)
#' @export
plot_evac_time <- function(result, column = NULL, ...) {
  if (!inherits(result, "evacpath_result")) stop("`result` must be an `evacpath_result`.", call. = FALSE)
  layer <- .or_null(result$time_grid, result$evac_polygons)
  if (is.null(layer)) { warning("No modeled evacuation-time layer is available.", call. = FALSE); return(invisible(result)) }
  candidates <- c("EvacTimeAvg", "time_min", "evac_time_min")
  column <- .or_null(column, candidates[candidates %in% names(layer)][1L])
  if (is.na(column) || is.null(column)) { warning("No modeled evacuation-time column was found.", call. = FALSE); return(invisible(result)) }
  values <- suppressWarnings(as.numeric(terra::values(layer)[[column]]))
  values <- values[is.finite(values)]
  breaks <- if (length(values) > 0L && diff(range(values)) > 0) pretty(range(values), n = 6) else NULL
  if (is.null(breaks)) {
    terra::plot(layer, column, col = "#F7BD86", plg = list(title = "Minutes"), ...)
  } else {
    cols <- grDevices::colorRampPalette(c("#FCE8D2", "#F7BD86", "#EB8A45", "#C4561C", "#7A3314"))(length(breaks) - 1L)
    terra::plot(layer, column, type = "interval", breaks = breaks, col = cols, border = NA,
      plg = list(title = "Minutes", legend = paste(format(utils::head(breaks, -1L), trim = TRUE), "to", format(breaks[-1L], trim = TRUE))), ...)
  }
  if (inherits(result$roads, "SpatVector")) terra::plot(result$roads, add = TRUE, col = "#14243B73", lwd = 0.5)
  no_route <- is.na(suppressWarnings(as.numeric(terra::values(layer)[[column]])))
  if (any(no_route)) terra::plot(layer[no_route, ], add = TRUE, col = "#B8C1C8", border = NA)
  if (inherits(result$escape_points, "SpatVector")) terra::plot(result$escape_points, add = TRUE, pch = 21, bg = "#4E9A2F", col = "white")
  invisible(result)
}

#' Plot scenario sensitivity
#' @param comparison An object returned by [compare_evac_scenarios()].
#' @param metric Scenario-summary column to display.
#' @param ... Passed to [graphics::barplot()].
#' @return The comparison, invisibly.
#' @examples
#' dem <- terra::rast(nrows = 7, ncols = 7, xmin = 0, xmax = 7, ymin = 0, ymax = 7,
#'   vals = 1, crs = "EPSG:3857")
#' hazard <- terra::as.polygons(terra::crop(dem, terra::ext(1, 6, 1, 6)), dissolve = TRUE)
#' roads <- terra::vect(matrix(c(0, 3.5, 7, 3.5), ncol = 2, byrow = TRUE),
#'   type = "lines", crs = "EPSG:3857")
#' comparison <- compare_evac_scenarios(
#'   scenarios = list(baseline = list(), slower = list(walking_speed_mps = 0.9)),
#'   hazard_zone = hazard, roads = roads, dem = dem, grid_resolution = 1,
#'   road_buffer_m = 0.2, escape_buffer_m = 0.3, final_road_buffer_m = 0.2,
#'   max_origins = 1, max_destinations = 2, seed = 1
#' )
#' plot_evac_scenarios(comparison)
#' @export
plot_evac_scenarios <- function(comparison, metric = "median_time_min", ...) {
  x <- evac_scenario_summary(comparison)
  if (!metric %in% names(x)) stop("`metric` is not available in the scenario summary.", call. = FALSE)
  graphics::barplot(x[[metric]], names.arg = x$scenario, ylab = if (grepl("time", metric)) "Modeled time (minutes)" else metric, col = "#b66a2e", ...)
  invisible(comparison)
}

#' @export
plot.evac_scenario_comparison <- function(x, ...) plot_evac_scenarios(x, ...)

#' Plot modeled high-use corridors
#' @param bottlenecks An object returned by [map_evac_bottlenecks()].
#' @param ... Passed to [terra::plot()].
#' @return The bottleneck object, invisibly.
#' @examples
#' template <- terra::rast(nrows = 5, ncols = 5, xmin = 0, xmax = 5, ymin = 0, ymax = 5,
#'   vals = 1, crs = "EPSG:3857")
#' routes <- sf::st_sf(
#'   route = c("a", "b"),
#'   geometry = sf::st_sfc(
#'     sf::st_linestring(matrix(c(0.5, 0.5, 4.5, 4.5), ncol = 2, byrow = TRUE)),
#'     sf::st_linestring(matrix(c(0.5, 4.5, 4.5, 0.5), ncol = 2, byrow = TRUE)),
#'     crs = 3857
#'   )
#' )
#' plot_evac_bottlenecks(map_evac_bottlenecks(routes = routes, template = template))
#' @export
plot_evac_bottlenecks <- function(bottlenecks, ...) {
  if (!inherits(bottlenecks, "evac_bottleneck")) stop("`bottlenecks` must be an `evac_bottleneck`.", call. = FALSE)
  if (!inherits(bottlenecks$density_raster, "SpatRaster")) { warning("No spatial bottleneck density output is available.", call. = FALSE); return(invisible(bottlenecks)) }
  terra::plot(bottlenecks$density_raster, ...)
  if (inherits(bottlenecks$high_density_polygons, "SpatVector")) terra::plot(bottlenecks$high_density_polygons, add = TRUE, col = "#b66a2e88", border = "#b66a2e")
  invisible(bottlenecks)
}
