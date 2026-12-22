#' Write evacpath outputs to disk
#'
#' Writes the main spatial outputs in an `evacpath_result` list to GeoPackage and
#' GeoTIFF files. Non-spatial objects, including the conductance surface, are not
#' written.
#'
#' @param result An object returned by `run_evacpath()`.
#' @param output_dir Output directory.
#' @param prefix Filename prefix.
#' @param overwrite Logical. Overwrite existing files. Defaults to `FALSE` to
#'   prevent accidental replacement of a prior modeled output set.
#' @param include_inputs Logical. Also write projected input layers.
#' @param write_manifest Logical. Write a CSV inventory of outputs.
#' @param write_metadata Logical. Write a plain-text reproducibility record.
#' @param write_summary Logical. Write the compact result summary as CSV.
#' @return A named character vector of written file paths.
#' @examples
#' dem <- terra::rast(nrows = 7, ncols = 7, xmin = 0, xmax = 7, ymin = 0, ymax = 7,
#'   vals = 1, crs = "EPSG:3857")
#' hazard_raster <- terra::crop(dem, terra::ext(1, 6, 1, 6))
#' hazard <- terra::as.polygons(hazard_raster, dissolve = TRUE)
#' roads <- terra::vect(matrix(c(0, 3.5, 7, 3.5), ncol = 2, byrow = TRUE),
#'   type = "lines", crs = "EPSG:3857")
#' result <- run_evacpath(
#'   hazard_zone = hazard,
#'   roads = roads,
#'   dem = dem,
#'   grid_resolution = 1,
#'   road_buffer_m = 0.2,
#'   escape_buffer_m = 0.3,
#'   final_road_buffer_m = 0.2,
#'   max_origins = 2,
#'   max_destinations = 2,
#'   seed = 1
#' )
#' out_dir <- file.path(tempdir(), "evacpath-example")
#' paths <- write_evac_outputs(result, output_dir = out_dir, prefix = "example")
#' unlink(out_dir, recursive = TRUE)
#' @export
write_evac_outputs <- function(
  result,
  output_dir,
  prefix = "evacpath",
  overwrite = FALSE,
  include_inputs = FALSE,
  write_manifest = TRUE,
  write_metadata = TRUE,
  write_summary = TRUE
) {
  if (!inherits(result, "evacpath_result")) {
    stop("`result` must be an object returned by `run_evacpath()`.", call. = FALSE)
  }
  if (!is.character(output_dir) || length(output_dir) != 1L || !nzchar(output_dir)) {
    stop("`output_dir` must be a single non-empty directory path.", call. = FALSE)
  }
  if (!is.character(prefix) || length(prefix) != 1L || !nzchar(prefix)) {
    stop("`prefix` must be a single non-empty character string.", call. = FALSE)
  }
  if (!dir.exists(output_dir)) {
    dir.create(output_dir, recursive = TRUE)
  }

  vector_names <- c(
    "evac_grid",
    "escape_points",
    "road_mask",
    "roads_buffer",
    "escape_buffer",
    "road_points",
    "distance_points",
    "clip_area",
    "evac_polygons",
    "time_grid"
  )

  raster_names <- character(0)

  if (isTRUE(include_inputs)) {
    vector_names <- c("hazard_zone", "escape_zone", "roads", "study_area", vector_names)
    raster_names <- c("dem", raster_names)
  }

  vector_present <- Filter(function(nm) inherits(result[[nm]], "SpatVector"), unique(vector_names))
  raster_present <- Filter(function(nm) inherits(result[[nm]], "SpatRaster"), unique(raster_names))
  planned <- c(
    file.path(output_dir, paste0(prefix, "_", vector_present, ".gpkg")),
    file.path(output_dir, paste0(prefix, "_", raster_present, ".tif")),
    if (isTRUE(write_manifest)) file.path(output_dir, paste0(prefix, "_manifest.csv")),
    if (isTRUE(write_summary)) file.path(output_dir, paste0(prefix, "_summary.csv")),
    if (isTRUE(write_metadata)) file.path(output_dir, paste0(prefix, "_metadata.txt"))
  )
  if (!isTRUE(overwrite) && any(file.exists(planned))) {
    stop("Output file already exists: ", paste(basename(planned[file.exists(planned)]), collapse = ", "),
      ". Use `overwrite = TRUE` to replace it.", call. = FALSE)
  }
  written <- character(0)
  manifest <- list()

  for (nm in unique(vector_names)) {
    obj <- result[[nm]]
    if (is.null(obj) || !inherits(obj, "SpatVector")) {
      next
    }
    path <- file.path(output_dir, paste0(prefix, "_", nm, ".gpkg"))
    terra::writeVector(obj, path, overwrite = overwrite)
    written[nm] <- path
    manifest[[length(manifest) + 1L]] <- .output_manifest_row(nm, path, "GPKG", class(obj)[1L], nrow(obj), "Spatial vector output")
  }

  for (nm in unique(raster_names)) {
    obj <- result[[nm]]
    if (is.null(obj) || !inherits(obj, "SpatRaster")) {
      next
    }
    path <- file.path(output_dir, paste0(prefix, "_", nm, ".tif"))
    terra::writeRaster(obj, path, overwrite = overwrite)
    written[nm] <- path
    manifest[[length(manifest) + 1L]] <- .output_manifest_row(nm, path, "GeoTIFF", class(obj)[1L], terra::ncell(obj), "Spatial raster output")
  }

  if (isTRUE(write_summary)) {
    path <- file.path(output_dir, paste0(prefix, "_summary.csv"))
    utils::write.csv(as.data.frame(evac_result_summary(result)), path, row.names = FALSE)
    written["summary"] <- path
  }
  if (isTRUE(write_metadata)) {
    path <- file.path(output_dir, paste0(prefix, "_metadata.txt"))
    .write_evac_metadata(result, path)
    written["metadata"] <- path
  }
  if (isTRUE(write_manifest)) {
    path <- file.path(output_dir, paste0(prefix, "_manifest.csv"))
    rows <- if (length(manifest)) do.call(rbind, manifest) else data.frame(object = character(), filename = character(), format = character(), class = character(), n_features_or_cells = integer(), description = character(), written = logical())
    utils::write.csv(rows, path, row.names = FALSE)
    written["manifest"] <- path
  }

  written
}

.output_manifest_row <- function(object, path, format, class, n, description) {
  data.frame(object = object, filename = basename(path), format = format, class = class,
    n_features_or_cells = as.numeric(n), description = description, written = file.exists(path), stringsAsFactors = FALSE)
}

.write_evac_metadata <- function(result, path) {
  parameters <- .or_null(result$parameters, list())
  values <- c(
    package_version = as.character(utils::packageVersion("evacpath")),
    R_version = R.version.string,
    terra_version = as.character(utils::packageVersion("terra")),
    sf_version = as.character(utils::packageVersion("sf")),
    leastcostpath_version = as.character(utils::packageVersion("leastcostpath")),
    target_crs = .or_null(result$target_crs, NA_character_),
    region_name = .or_null(result$region_name, NA_character_),
    seed = .or_null(parameters$seed, NA),
    walking_speed_mps = .or_null(parameters$walking_speed_mps, NA),
    time_method = .or_null(parameters$time_method, NA_character_),
    grid_resolution = paste(.or_null(parameters$grid_resolution, NA), collapse = ","),
    road_buffer_m = .or_null(parameters$road_buffer_m, NA),
    escape_buffer_m = .or_null(parameters$escape_buffer_m, NA),
    final_road_buffer_m = .or_null(parameters$final_road_buffer_m, NA),
    clip_mode = .or_null(parameters$clip_mode, NA_character_),
    lcp_cost_function = .result_lcp_value(parameters$lcp_cost_function),
    lcp_neighbours = .result_lcp_value(parameters$lcp_neighbours),
    lcp_crit_slope = .or_null(parameters$lcp_crit_slope, NA),
    lcp_max_slope = .or_null(parameters$lcp_max_slope, NA),
    created = format(Sys.time(), tz = "UTC", usetz = TRUE)
  )
  writeLines(paste(names(values), values, sep = ": "), path)
}
