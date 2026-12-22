# Internal utilities ---------------------------------------------------------

.raster_ext <- c("tif", "tiff", "img", "grd", "nc", "asc")
.vector_ext <- c("gpkg", "shp", "geojson", "json", "kml", "gml")

#' Read a spatial input
#'
#' Accepts an existing `terra` object or a file path and returns a `SpatRaster`
#' or `SpatVector`. Raster-like extensions are read with [terra::rast()] and
#' vector-like extensions are read with [terra::vect()].
#'
#' @param x A `SpatRaster`, `SpatVector`, or file path.
#' @return A `SpatRaster` or `SpatVector`.
#' @examples
#' r <- terra::rast(nrows = 2, ncols = 2, vals = 1)
#' read_spatial(r)
#' @export
read_spatial <- function(x) {
  if (inherits(x, c("SpatRaster", "SpatVector"))) {
    return(x)
  }

  if (!is.character(x) || length(x) != 1L) {
    stop("Input must be a SpatRaster, SpatVector, or single file path.", call. = FALSE)
  }

  if (!file.exists(x)) {
    stop("File does not exist: ", x, call. = FALSE)
  }

  ext <- tolower(utils::tail(strsplit(x, "\\.")[[1]], 1L))

  if (ext %in% .raster_ext) {
    return(terra::rast(x))
  }

  if (ext %in% .vector_ext) {
    return(terra::vect(x))
  }

  stop(
    "Unknown spatial file extension: .", ext,
    ". Use a terra SpatRaster/SpatVector or a known raster/vector file.",
    call. = FALSE
  )
}

.project_to <- function(x, target_crs = NULL) {
  if (is.null(target_crs)) {
    return(x)
  }

  if (is.na(terra::crs(x))) {
    stop("Cannot project an object with a missing CRS.", call. = FALSE)
  }

  terra::project(x, target_crs)
}

.assert_projected_metre_crs <- function(x, name) {
  crs_text <- tryCatch(terra::crs(x), error = function(e) NA_character_)
  if (is.na(crs_text) || !nzchar(crs_text)) {
    stop("`", name, "` is missing a coordinate reference system.", call. = FALSE)
  }
  if (terra::is.lonlat(x)) {
    stop("`", name, "` uses longitude/latitude. Supply `target_crs` with a projected ",
      "CRS in meters so route lengths are in meters.", call. = FALSE)
  }
  units <- tryCatch(tolower(sf::st_crs(crs_text)$units_gdal), error = function(e) NA_character_)
  if (!is.na(units) && !units %in% c("metre", "meter", "metres", "meters", "m")) {
    stop("`", name, "` uses ", units, " as map units. Supply `target_crs` with a ",
      "projected CRS in meters.", call. = FALSE)
  }
  invisible(x)
}

.assert_same_crs <- function(xs) {
  has_crs <- vapply(xs, function(x) nzchar(terra::crs(x)), logical(1))
  if (!all(has_crs)) {
    stop("Missing coordinate reference system: ", paste(names(xs)[!has_crs], collapse = ", "),
      ".", call. = FALSE)
  }
  reference <- xs[[1]]
  mismatched <- names(xs)[!vapply(xs, function(x) terra::same.crs(reference, x), logical(1))]
  if (length(mismatched) > 0L) {
    stop("Spatial inputs must share one CRS. Not matching `", names(xs)[1], "`: ",
      paste(mismatched, collapse = ", "), ". Supply `target_crs` to project them.", call. = FALSE)
  }
  invisible(xs)
}

.as_hazard_polygon <- function(x, dissolve = TRUE) {
  if (inherits(x, "SpatRaster")) {
    # Assumes non-NA cells represent the hazard area. Users can prepare the
    # raster with prepare_hazard_zone() when a threshold is needed.
    x <- terra::as.polygons(x, dissolve = dissolve, na.rm = TRUE)
  }

  if (!inherits(x, "SpatVector")) {
    stop("Hazard zone must be a SpatRaster or SpatVector.", call. = FALSE)
  }

  if (dissolve) {
    x <- .safe_aggregate(x)
  }

  x
}

.safe_aggregate <- function(x) {
  tryCatch(
    terra::aggregate(x, dissolve = TRUE),
    error = function(e) terra::aggregate(x)
  )
}

.safe_as_lines <- function(x) {
  tryCatch(
    terra::as.lines(x),
    error = function(e) {
      stop("Could not convert object to lines: ", conditionMessage(e), call. = FALSE)
    }
  )
}

.combine_vectors <- function(...) {
  xs <- list(...)
  xs <- xs[!vapply(xs, is.null, logical(1))]

  if (length(xs) == 0L) {
    return(NULL)
  }
  if (length(xs) == 1L) {
    return(xs[[1]])
  }

  out <- xs[[1]]
  for (i in seq.int(2L, length(xs))) {
    out <- tryCatch(
      rbind(out, xs[[i]]),
      error = function(e) terra::vect(c(out, xs[[i]]))
    )
  }
  out
}

.has_column <- function(x, name) {
  name %in% names(x)
}

.stop_empty <- function(x, what) {
  n <- tryCatch(nrow(x), error = function(e) NA_integer_)
  if (is.na(n)) {
    n <- tryCatch(length(x), error = function(e) NA_integer_)
  }
  if (!is.na(n) && n == 0L) {
    stop(what, " is empty.", call. = FALSE)
  }
  invisible(x)
}

.validate_lcp_settings <- function(
  lcp_cost_function,
  lcp_neighbours,
  lcp_crit_slope,
  lcp_max_slope
) {
  if (
    !is.function(lcp_cost_function) &&
      !(is.character(lcp_cost_function) && length(lcp_cost_function) == 1L &&
          !is.na(lcp_cost_function) && nzchar(lcp_cost_function))
  ) {
    stop("`lcp_cost_function` must be a single character string or a function.", call. = FALSE)
  }

  valid_neighbours <- is.matrix(lcp_neighbours) ||
    (
      is.numeric(lcp_neighbours) &&
        length(lcp_neighbours) == 1L &&
        !is.na(lcp_neighbours) &&
        lcp_neighbours %in% c(4, 8, 16, 32, 48)
    )

  if (!valid_neighbours) {
    stop("`lcp_neighbours` must be one of 4, 8, 16, 32, 48, or a custom matrix.", call. = FALSE)
  }

  if (!is.numeric(lcp_crit_slope) || length(lcp_crit_slope) != 1L ||
      is.na(lcp_crit_slope) || !is.finite(lcp_crit_slope)) {
    stop("`lcp_crit_slope` must be a single finite numeric value.", call. = FALSE)
  }

  if (!is.null(lcp_max_slope) &&
      (!is.numeric(lcp_max_slope) || length(lcp_max_slope) != 1L ||
        is.na(lcp_max_slope) || !is.finite(lcp_max_slope))) {
    stop("`lcp_max_slope` must be NULL or a single finite numeric value.", call. = FALSE)
  }

  invisible(TRUE)
}
