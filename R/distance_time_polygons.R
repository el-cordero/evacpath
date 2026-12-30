#' Calculate a least-cost path between one origin and one destination
#'
#' Compatibility wrapper around [leastcostpath::create_lcp()] that returns `NULL`
#' when a path cannot be created.
#'
#' @param cs A `leastcostpath` conductance surface.
#' @param origin Origin point.
#' @param destination Destination point.
#' @return A least-cost path object or `NULL`.
#' @examples
#' dem <- terra::rast(nrows = 5, ncols = 5, xmin = 0, xmax = 5, ymin = 0, ymax = 5,
#'   vals = 1, crs = "EPSG:3857")
#' cs <- make_conductance_surface(dem)
#' origin <- terra::vect(data.frame(x = 0.5, y = 0.5), geom = c("x", "y"), crs = "EPSG:3857")
#' destination <- terra::vect(data.frame(x = 4.5, y = 4.5), geom = c("x", "y"), crs = "EPSG:3857")
#' calculate_lc_path(cs, origin, destination)
#' @export
calculate_lc_path <- function(cs, origin, destination) {
  tryCatch(
    leastcostpath::create_lcp(
      x = cs,
      origin = origin,
      destination = destination,
      check_locations = TRUE
    ),
    error = function(e) NULL
  )
}

#' Calculate the minimum path distance from a list of least-cost paths
#'
#' @param lc_paths_list A list of least-cost path line vectors.
#' @return Minimum non-zero, finite path distance.
#' @examples
#' line <- terra::vect(matrix(c(0, 0, 1, 1), ncol = 2, byrow = TRUE),
#'   type = "lines", crs = "EPSG:3857")
#' calculate_min_dist(list(line))
#' @export
calculate_min_dist <- function(lc_paths_list) {
  lc_paths <- terra::vect(lc_paths_list)
  d <- terra::perim(lc_paths)
  d <- d[is.finite(d) & d != 0]

  if (length(d) == 0L) {
    return(Inf)
  }

  min(d)
}

# Routing internals -----------------------------------------------------------

# Cells visited by each least-cost path. leastcostpath::create_lcp() builds each
# path from the centres of every cell on the shortest-path vertex sequence, in
# order from origin to destination, so the vertices map back to cells exactly.
.path_cells <- function(paths, cs_rast) {
  g <- terra::geom(paths)
  cells <- terra::cellFromXY(cs_rast, g[, c("x", "y"), drop = FALSE])
  unname(split(cells, factor(g[, "geom"], levels = seq_len(nrow(paths)))))
}

# Accumulated cost of each path. leastcostpath stores the conductance of a step
# as speed / step length, so 1 / conductance is the time of that step in the
# cost function's speed units. Summing it along the path gives the quantity
# that leastcostpath minimised when it chose the path.
.path_costs <- function(cs, cell_list) {
  vapply(cell_list, function(cells) {
    cells <- cells[c(TRUE, diff(cells) != 0)]
    if (length(cells) < 2L) {
      return(0)
    }
    k <- as.numeric(cs$conductanceMatrix[cbind(cells[-length(cells)], cells[-1L])])
    if (any(!is.finite(k) | k <= 0)) {
      return(NA_real_)
    }
    sum(1 / k)
  }, numeric(1))
}

# Speed the cost function gives on level ground, in its own units. Measured on a
# flat 3 x 3 probe surface so it works for named and user-supplied cost
# functions alike: the probe's orthogonal steps are 1 unit long, so their
# conductance equals the level-ground speed.
.level_ground_speed <- function(cs) {
  flat <- terra::rast(nrows = 3, ncols = 3, xmin = 0, xmax = 3, ymin = 0, ymax = 3,
    vals = 0, crs = "EPSG:3857")
  probe <- suppressMessages(leastcostpath::create_slope_cs(
    flat, cost_function = cs$costFunction, neighbours = 4
  ))
  speed <- as.numeric(probe$conductanceMatrix[5, 6])
  if (!is.finite(speed) || speed <= 0) {
    stop("The cost function does not give a positive speed on level ground, ",
      "so slope-adjusted time cannot be scaled to `walking_speed_mps`.", call. = FALSE)
  }
  speed
}

.validate_walking_speed <- function(walking_speed_mps) {
  if (!is.numeric(walking_speed_mps) || length(walking_speed_mps) != 1L ||
      is.na(walking_speed_mps) || !is.finite(walking_speed_mps) || walking_speed_mps <= 0) {
    stop("`walking_speed_mps` must be a single positive number.", call. = FALSE)
  }
  invisible(walking_speed_mps)
}

# TRUE for each exit that lies on a cell a route can enter. Exits outside the
# surface, or on a cell with no elevation or no walkable neighbour, are FALSE.
.exit_on_walkable_cell <- function(cs_rast, exits) {
  if (!terra::same.crs(exits, cs_rast)) {
    exits <- terra::project(exits, terra::crs(cs_rast))
  }
  value <- terra::extract(cs_rast, terra::crds(exits))[[1L]]
  is.finite(value) & value > 0
}

.warn_unusable_exits <- function(usable) {
  if (all(usable)) {
    return(invisible(usable))
  }
  warning(
    if (any(usable)) {
      paste0(sum(!usable), " of ", length(usable), " exits cannot be reached")
    } else {
      paste0("None of the ", length(usable), " exits can be reached")
    },
    " because they are not on a walkable cell. Check that `dem` has values at the ",
    "exits: an elevation raster clipped to the hazard zone often stops just short ",
    "of them. Otherwise, the road or exit buffer may be narrower than a cell.",
    call. = FALSE
  )
  invisible(usable)
}

#' Calculate travel time and distance from origins to the nearest safety exit
#'
#' For each origin, finds the least-cost route over the conductance surface to
#' every candidate exit, keeps the best one, and records its length and walking
#' time. Every origin appears in the output: origins that cannot reach any exit
#' are kept with `reachable = FALSE` and no time, and origins that sit on an exit
#' get a time of zero.
#'
#' With `time_method = "slope_adjusted"` (the default) the exit with the
#' shortest walking time is chosen, and the time accounts for slope: each step
#' of the route is walked at `walking_speed_mps` multiplied by the cost
#' function's speed on that step's slope relative to its speed on level ground.
#' For Tobler's hiking function this means about 1.19 times the level speed on a
#' gentle 5% descent, 0.70 times on a 10% climb and half on a 20% climb. `walking_speed_mps` is
#' therefore the speed on level ground.
#'
#' With `time_method = "constant_speed"` the exit with the shortest route
#' length is chosen and time is that length divided by `walking_speed_mps`, so
#' slope only affects which roads a route follows. This reproduces versions of
#' evacpath before 0.2.0.
#'
#' An exit can only be reached if it lies on a walkable cell of `cs`. A warning
#' counts the exits that do not, which usually means that the elevation data
#' stop short of them.
#'
#' @param cs A `leastcostpath` conductance surface.
#' @param origins Origin points.
#' @param destinations Escape/safety destination points.
#' @param include_destinations Logical. Add destination points with distance
#'   and time of zero.
#' @param progress Logical. Print simple progress messages.
#' @param progress_every Integer. Print progress every `n` origins when `progress = TRUE`.
#' @param check_locations Logical passed to `leastcostpath::create_lcp()`. The default
#'   is `FALSE` for speed after inputs have already been projected and cropped.
#' @param return_routes Logical. If `TRUE`, also return the selected route for
#'   each reachable origin and the unreachable origins.
#' @param walking_speed_mps Walking speed in meters per second on level ground.
#' @param time_method `"slope_adjusted"` (default) or `"constant_speed"`. See
#'   Details.
#' @return A point `SpatVector` with one row per origin (`type = "road"`) and,
#'   when `include_destinations = TRUE`, one row per exit (`type = "escape"`).
#'   Columns: `origin_id`, `destination_id` (row of `destinations` that was
#'   chosen), `reachable`, `distance` (route length in map units), `time_min`
#'   (time from the chosen `time_method`), `time_constant_min`,
#'   `time_slope_adjusted_min`, `time_method` and `type`. When
#'   `return_routes = TRUE`, returns a list with `distance_points`, `routes`, and
#'   `unreachable_origins`.
#' @examples
#' dem <- terra::rast(nrows = 5, ncols = 5, xmin = 0, xmax = 5, ymin = 0, ymax = 5,
#'   vals = 1, crs = "EPSG:3857")
#' cs <- make_conductance_surface(dem)
#' origins <- terra::vect(data.frame(x = 0.5, y = 0.5), geom = c("x", "y"), crs = "EPSG:3857")
#' destinations <- terra::vect(data.frame(x = 4.5, y = 4.5), geom = c("x", "y"), crs = "EPSG:3857")
#' calc_min_distance_to_safety(cs, origins, destinations)
#' @export
calc_min_distance_to_safety <- function(
  cs,
  origins,
  destinations,
  include_destinations = TRUE,
  progress = FALSE,
  progress_every = 1L,
  check_locations = FALSE,
  return_routes = FALSE,
  walking_speed_mps = 1.22,
  time_method = c("slope_adjusted", "constant_speed")
) {
  time_method <- match.arg(time_method)
  .validate_walking_speed(walking_speed_mps)

  origins <- read_spatial(origins)
  destinations <- read_spatial(destinations)

  cs_rast <- leastcostpath::rasterise(cs)
  if (!terra::same.crs(origins, cs_rast)) {
    origins <- terra::project(origins, terra::crs(cs_rast))
  }
  if (!terra::same.crs(destinations, cs_rast)) {
    destinations <- terra::project(destinations, terra::crs(cs_rast))
  }

  # Keep each exit's row number in the caller's `destinations` so the chosen
  # exit can be reported even after out-of-extent exits are cropped away.
  destinations <- terra::deepcopy(destinations)
  destinations$.evacpath_destination_id <- seq_len(nrow(destinations))
  all_destinations <- destinations
  destinations <- terra::crop(destinations, cs_rast, ext = TRUE)

  .stop_empty(origins, "Origin points")
  .stop_empty(destinations, "Destination points")

  progress_every <- as.integer(progress_every)
  if (is.na(progress_every) || progress_every < 1L) {
    progress_every <- 1L
  }

  n_origins <- nrow(origins)
  dest_ids <- as.integer(destinations$.evacpath_destination_id)
  dest_cells <- terra::cellFromXY(cs_rast, terra::crds(destinations))
  origin_xy <- terra::crds(origins)
  origin_cells <- terra::cellFromXY(cs_rast, origin_xy)
  .warn_unusable_exits(.exit_on_walkable_cell(cs_rast, all_destinations))
  level_speed <- .level_ground_speed(cs)

  if (isTRUE(progress)) {
    message("Calculating least-cost routes for ", n_origins, " origins and ",
      nrow(destinations), " destinations (time method: ", time_method, ").")
    message("Conductance raster: ", paste(terra::res(cs_rast), collapse = " x "),
      " map units; ", terra::ncell(cs_rast), " cells.")
  }

  rows <- vector("list", n_origins)
  selected_routes <- vector("list", n_origins)
  origin_row <- function(i, dest_id = NA_integer_, length_m = NA_real_, cost = NA_real_) {
    reachable <- !is.na(dest_id)
    constant <- length_m / walking_speed_mps / 60
    slope <- cost * level_speed / walking_speed_mps / 60
    data.frame(
      x = origin_xy[i, 1], y = origin_xy[i, 2],
      origin_id = i, destination_id = dest_id, reachable = reachable,
      distance = length_m,
      time_min = if (time_method == "slope_adjusted") slope else constant,
      time_constant_min = constant, time_slope_adjusted_min = slope,
      time_method = time_method, type = "road", stringsAsFactors = FALSE
    )
  }

  for (i in seq_len(n_origins)) {
    if (isTRUE(progress) && (i %% progress_every == 0L || i == 1L || i == n_origins)) {
      message("Processing origin ", i, " of ", n_origins)
    }

    # An origin in the same cell as an exit is already at safety.
    on_exit <- which(dest_cells == origin_cells[i])
    if (length(on_exit) > 0L) {
      rows[[i]] <- origin_row(i, dest_ids[on_exit[1L]], 0, 0)
      next
    }

    paths <- tryCatch(
      suppressWarnings(suppressMessages(leastcostpath::create_lcp(
        x = cs,
        origin = origins[i, ],
        destination = destinations,
        check_locations = check_locations
      ))),
      error = function(e) NULL
    )

    if (is.null(paths) || nrow(paths) == 0L) {
      rows[[i]] <- origin_row(i)
      next
    }

    path_length <- terra::perim(paths)
    path_cost <- .path_costs(cs, .path_cells(paths, cs_rast))
    to_cell <- as.integer(paths$toCell)
    valid <- is.finite(path_length) & path_length > 0 & to_cell %in% dest_cells
    if (time_method == "slope_adjusted") {
      valid <- valid & is.finite(path_cost)
    }

    if (!any(valid)) {
      rows[[i]] <- origin_row(i)
      next
    }

    key <- if (time_method == "slope_adjusted") path_cost else path_length
    best <- which(valid)[which.min(key[valid])]
    rows[[i]] <- origin_row(i, dest_ids[match(to_cell[best], dest_cells)],
      path_length[best], path_cost[best])

    if (isTRUE(return_routes)) {
      route <- sf::st_as_sf(paths[best, ])
      route$origin_id <- i
      route$destination_id <- rows[[i]]$destination_id
      route$distance <- rows[[i]]$distance
      route$time_min <- rows[[i]]$time_min
      selected_routes[[i]] <- route
    }
  }

  out <- do.call(rbind, rows)
  unreachable <- !out$reachable
  if (all(unreachable)) {
    warning("No finite least-cost paths were found from origins to destinations.", call. = FALSE)
  } else if (any(unreachable)) {
    warning(sum(unreachable), " of ", n_origins, " origins could not reach any exit. ",
      "They are kept with `reachable = FALSE` and no time, and are mapped as having no route.",
      call. = FALSE)
  }

  if (isTRUE(include_destinations)) {
    dest_xy <- terra::crds(destinations)
    out <- rbind(out, data.frame(
      x = dest_xy[, 1], y = dest_xy[, 2],
      origin_id = NA_integer_, destination_id = dest_ids, reachable = TRUE,
      distance = 0, time_min = 0, time_constant_min = 0, time_slope_adjusted_min = 0,
      time_method = time_method, type = "escape", stringsAsFactors = FALSE
    ))
  }

  distance_points <- terra::vect(out, geom = c("x", "y"), crs = terra::crs(origins))

  if (!isTRUE(return_routes)) {
    return(distance_points)
  }

  routes <- selected_routes[!vapply(selected_routes, is.null, logical(1))]
  routes <- if (length(routes) > 0L) do.call(rbind, routes) else NULL

  list(
    distance_points = distance_points,
    routes = routes,
    unreachable_origins = origins[unreachable, ]
  )
}

#' Convert distance to evacuation time
#'
#' @param distance_m Distance in meters.
#' @param walking_speed_mps Walking speed in meters per second. The paper-style
#'   default is 1.22 m/s, but this should be changed for local planning scenarios.
#' @param units Output units: `"minutes"`, `"seconds"`, or `"hours"`.
#' @return Numeric vector of evacuation times.
#' @examples
#' calc_evac_time(c(0, 120, 240), walking_speed_mps = 1.2)
#' @export
calc_evac_time <- function(distance_m, walking_speed_mps = 1.22, units = "minutes") {
  units <- match.arg(units, choices = c("minutes", "seconds", "hours"))

  .validate_walking_speed(walking_speed_mps)

  seconds <- distance_m / walking_speed_mps

  switch(
    units,
    seconds = seconds,
    minutes = seconds / 60,
    hours = seconds / 3600
  )
}

#' Create evacuation-distance and evacuation-time polygons
#'
#' Creates Voronoi polygons from least-cost distance points and optionally clips
#' the output to an inundated road/study mask. Each polygon takes the time of its
#' point: the routed `time_min` when the points come from
#' [calc_min_distance_to_safety()], otherwise `distance` divided by
#' `walking_speed_mps`. Polygons around origins that could not reach an exit
#' have no time (`NA`).
#'
#' @param distance_points Point output from `calc_min_distance_to_safety()`.
#' @param clip_area Optional polygon used to crop the Voronoi output.
#' @param walking_speed_mps Walking speed in meters per second, used only when
#'   `distance_points` has no `time_min` column.
#' @param region_name Optional region/municipality name stored in the output.
#' @param distance_col Name of the output distance column.
#' @param time_col Name of the output time column.
#' @return A polygon `SpatVector`.
#' @examples
#' pts <- terra::vect(
#'   data.frame(x = c(0, 1, 0, 1), y = c(0, 0, 1, 1), distance = c(0, 5, 10, 15)),
#'   geom = c("x", "y"),
#'   crs = "EPSG:3857"
#' )
#' clip <- terra::as.polygons(terra::rast(nrows = 2, ncols = 2, xmin = -1, xmax = 2,
#'   ymin = -1, ymax = 2, vals = 1, crs = "EPSG:3857"), dissolve = TRUE)
#' make_evac_polygons(pts, clip_area = clip)
#' @export
make_evac_polygons <- function(
  distance_points,
  clip_area = NULL,
  walking_speed_mps = 1.22,
  region_name = NULL,
  distance_col = "DistToSafety",
  time_col = "EvacTimeAvg"
) {
  distance_points <- read_spatial(distance_points)

  if (!"distance" %in% names(distance_points)) {
    stop("`distance_points` must contain a `distance` column.", call. = FALSE)
  }

  v <- terra::voronoi(distance_points)
  # Use the time calculated along each route when it is available; convert
  # distance at a constant speed only for point layers that carry no time.
  v[[time_col]] <- if ("time_min" %in% names(v)) {
    as.numeric(v$time_min)
  } else {
    calc_evac_time(as.numeric(v$distance), walking_speed_mps, units = "minutes")
  }
  v[[distance_col]] <- as.numeric(v$distance)

  if (!is.null(region_name)) {
    v$Region <- region_name
  }

  keep <- c(if (!is.null(region_name)) "Region", distance_col, time_col)
  v <- v[, keep]

  if (!is.null(clip_area)) {
    clip_area <- read_spatial(clip_area)
    v <- terra::crop(v, clip_area)
  }

  v
}
