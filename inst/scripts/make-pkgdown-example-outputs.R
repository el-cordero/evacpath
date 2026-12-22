# Generate compact, reviewable pkgdown example outputs from packaged data.
# Run this script from the package root after changing the example workflow.

if (!file.exists("DESCRIPTION")) {
  stop("Run this script from the evacpath package root.", call. = FALSE)
}

library(terra)

if (requireNamespace("devtools", quietly = TRUE)) {
  devtools::load_all(".", quiet = TRUE)
} else {
  library(evacpath)
}

target_crs <- "EPSG:32748"
focus_extent <- ext(669000, 675000, 9223000, 9225000)
figure_dir <- file.path("man", "figures")
data_dir <- file.path("inst", "extdata")

dir.create(figure_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(data_dir, recursive = TRUE, showWarnings = FALSE)

focus_polygon <- as.polygons(focus_extent, crs = target_crs)
dem_raw <- rast(system.file("extdata/dem.tif", package = "evacpath"))
roads_raw <- vect(system.file("extdata/rds.gpkg", package = "evacpath"))
inundation_raw <- rast(system.file(
  "extdata/tsunami_inundation_depth.tif",
  package = "evacpath"
))

# Crop raw inputs before preparing zones or calculating routes.
source_focus <- project(focus_polygon, crs(dem_raw))
dem <- crop(dem_raw, source_focus)
roads_raw <- crop(roads_raw, source_focus)
inundation <- crop(inundation_raw, source_focus)

zones <- prepare_tsunami_zones(
  inundation = inundation,
  dem = dem,
  target_crs = target_crs,
  inundation_threshold = 0,
  dem_sign_multiplier = 1,
  as_polygon = TRUE,
  dissolve = TRUE
)

roads <- clean_roads(
  roads_raw,
  exclude = list(field = "man_made", values = "pier"),
  target_crs = target_crs
)

hazard_zone <- crop(zones$hazard_zone, focus_extent)
escape_zone <- crop(zones$escape_zone, focus_extent)
dem <- crop(zones$dem, focus_extent)
roads <- crop(roads, focus_extent)

roads_for_escape <- crop_roads_to_inner_extent(
  roads = roads,
  zone = escape_zone,
  inset_x_m = 0,
  inset_y_m = 300
)

escape_boundary_zone <- make_road_aware_escape_zone(
  escape_zone = escape_zone,
  roads = roads_for_escape,
  road_buffer_m = 2,
  crop_buffer_m = 3
)

escape_points <- find_escape_points(
  hazard_zone = escape_boundary_zone,
  roads = roads_for_escape
)
escape_points <- crop(escape_points, focus_extent)

run_args <- list(
  hazard_zone = hazard_zone,
  escape_zone = escape_zone,
  roads = roads_for_escape,
  dem = dem,
  target_crs = target_crs,
  road_buffer_m = 2,
  escape_buffer_m = 5,
  final_road_buffer_m = 3,
  escape_roads_inset_x_m = 0,
  escape_roads_inset_y_m = 0,
  road_aware_escape_zone = TRUE,
  max_origins = 40,
  max_destinations = 12,
  seed = 23401,
  walking_speed_mps = 1.22,
  clip_mode = "hazard",
  progress = FALSE,
  keep_routes = TRUE
)

result <- do.call(run_evacpath, run_args)

road_distances <- terra::values(result$distance_points)
road_distances <- road_distances[road_distances$type == "road", , drop = FALSE]
# Routed, slope-adjusted walking time for each origin that reached an exit.
road_times <- road_distances$time_min[road_distances$reachable]

input_summary <- data.frame(
  metric = c(
    "Coordinate reference system",
    "Hazard-zone area (square km)",
    "Road features",
    "Candidate safety exits",
    "Sampled road origins"
  ),
  value = c(
    target_crs,
    format(round(sum(terra::expanse(hazard_zone, unit = "km")), 3), nsmall = 3),
    nrow(roads),
    nrow(result$escape_points),
    nrow(result$road_points)
  ),
  stringsAsFactors = FALSE
)

time_summary <- data.frame(
  metric = c(
    "Minimum modeled time (minutes)",
    "Median modeled time (minutes)",
    "Mean modeled time (minutes)",
    "Maximum modeled time (minutes)",
    "Origins",
    "Destinations",
    "Walking speed (m/s)"
  ),
  value = c(
    round(min(road_times), 2),
    round(stats::median(road_times), 2),
    round(mean(road_times), 2),
    round(max(road_times), 2),
    nrow(result$road_points),
    nrow(result$escape_points),
    result$parameters$walking_speed_mps
  ),
  stringsAsFactors = FALSE
)

scenario_args <- run_args
scenario_args$max_origins <- 25
scenario_args$max_destinations <- 8
scenario_args$keep_routes <- FALSE

comparison <- suppressWarnings(do.call(
  compare_evac_scenarios,
  c(
    list(
      scenarios = list(
        baseline = list(walking_speed_mps = 1.22),
        slow_walkers = list(walking_speed_mps = 0.75),
        conservative_routing = list(lcp_neighbours = 8, lcp_max_slope = 30)
      ),
      quiet = TRUE
    ),
    scenario_args
  )
))

scenario_summary <- comparison$summary
scenario_summary$note <- c(
  "Baseline walking-speed and routing assumptions.",
  "Changes time conversion; route distance is held by the same routing setup.",
  "Uses 8 neighbours and a 30 percent maximum slope."
)

bottlenecks <- tryCatch(
  map_evac_bottlenecks(
    evac_result = result,
    quantile_threshold = 0.9,
    return_polygons = TRUE
  ),
  error = function(e) NULL
)

diagnostics <- diagnose_evac_model(
  hazard_zone = result$hazard_zone,
  roads = result$roads,
  dem = result$dem,
  target_crs = target_crs,
  escape_zone = result$escape_zone,
  origins = result$road_points,
  destinations = result$escape_points,
  check_reachability = FALSE
)

diagnostic_summary <- data.frame(
  check = c(
    "Errors", "Warnings", "Informational checks", "Road features",
    "Sampled origins", "Candidate safety exits", "DEM resolution (m)"
  ),
  result = c(
    diagnostics$summary$n_errors,
    diagnostics$summary$n_warnings,
    diagnostics$summary$n_info,
    diagnostics$summary$n_roads,
    diagnostics$summary$n_origins,
    diagnostics$summary$n_destinations,
    paste(
      format(round(diagnostics$summary$dem_resolution_x, 2), nsmall = 2),
      format(round(diagnostics$summary$dem_resolution_y, 2), nsmall = 2),
      sep = " x "
    )
  ),
  stringsAsFactors = FALSE
)

output_objects <- data.frame(
  object = c(
    "hazard_zone",
    "escape_points",
    "road_points",
    "distance_points",
    "evac_polygons / time_grid"
  ),
  purpose = c(
    "Land-only area used for evacuation origins and mapped output.",
    "Candidate safety exits identified at the selected escape boundary.",
    "Sampled road-based origins used for least-cost calculations.",
    "Modeled distance to safety for sampled origins and zero-distance exits.",
    "Polygonized modeled distance and time surface for map output."
  ),
  stringsAsFactors = FALSE
)

utils::write.csv(
  input_summary,
  file.path(data_dir, "pkgdown-example-input-summary.csv"),
  row.names = FALSE
)
utils::write.csv(
  time_summary,
  file.path(data_dir, "pkgdown-example-time-summary.csv"),
  row.names = FALSE
)
utils::write.csv(
  scenario_summary,
  file.path(data_dir, "pkgdown-example-scenario-summary.csv"),
  row.names = FALSE
)
utils::write.csv(
  output_objects,
  file.path(data_dir, "pkgdown-example-output-objects.csv"),
  row.names = FALSE
)
utils::write.csv(
  diagnostic_summary,
  file.path(data_dir, "pkgdown-example-diagnostic-summary.csv"),
  row.names = FALSE
)

# Shared figure style -------------------------------------------------------
# Colours follow the package logo: navy ink, hazard orange, sea blue and
# safety green. Exits are always green; hazard is always orange.
ep <- list(
  ink = "#14243B", sea = "#1F6FA8", hazard = "#E0631E", safe = "#4E9A2F",
  rule = "#D6DEE4", paper = "#FFFFFF"
)
# Five-minute classes, only as many as the modeled times need.
time_breaks <- seq(0, max(5, ceiling(max(road_times) / 5) * 5), by = 5)
time_cols <- grDevices::colorRampPalette(c("#FCE8D2", "#F7BD86", "#EB8A45", "#C4561C", "#7A3314"))(length(time_breaks) - 1)
dem_cols <- grDevices::colorRampPalette(c("#F4F6F7", "#C9D1D6", "#8E9BA4"))(32)

map_device <- function(name, height = 630) {
  png(file.path(figure_dir, name), width = 1600, height = height, res = 200, bg = ep$paper)
}
legend_below <- function(...) {
  graphics::legend("bottom", horiz = TRUE, bty = "n", xpd = NA, inset = c(0, -0.165),
    cex = 0.9, text.col = ep$ink, ...)
}

local({
  map_device("pkgdown-example-inputs.png")
  oldpar <- par(no.readonly = TRUE)
  on.exit({ par(oldpar); dev.off() }, add = TRUE)
  par(mar = c(2.2, 0.3, 0.3, 0.3), bg = ep$paper)
  plot(dem, ext = focus_extent, col = dem_cols, axes = FALSE, legend = FALSE, mar = NA)
  plot(hazard_zone, add = TRUE, col = paste0(ep$hazard, "8C"), border = NA)
  plot(roads, add = TRUE, col = ep$ink, lwd = 0.5)
  plot(result$escape_points, add = TRUE, pch = 21, bg = ep$safe, col = "white", cex = 1.15, lwd = 1.3)
  legend_below(
    legend = c("Hazard zone (land)", "Roads and paths", "Candidate safety exits"),
    pch = c(15, NA, 21), lty = c(NA, 1, NA), lwd = c(NA, 1, NA),
    col = c(paste0(ep$hazard, "8C"), ep$ink, "white"), pt.bg = c(NA, NA, ep$safe),
    pt.cex = c(1.6, NA, 1.1)
  )
})

local({
  map_device("pkgdown-example-time.png")
  oldpar <- par(no.readonly = TRUE)
  on.exit({ par(oldpar); dev.off() }, add = TRUE)
  par(mar = c(2.2, 0.3, 0.3, 0.3), bg = ep$paper)
  plot(dem, ext = focus_extent, col = "#EEF1F3", axes = FALSE, legend = FALSE, mar = NA)
  plot(result$time_grid, "EvacTimeAvg", add = TRUE, breaks = time_breaks,
    col = time_cols, border = NA, legend = FALSE)
  plot(result$roads, add = TRUE, col = paste0(ep$ink, "73"), lwd = 0.4)
  plot(result$escape_points, add = TRUE, pch = 21, bg = ep$safe, col = "white", cex = 1.15, lwd = 1.3)
  legend_below(
    legend = c(paste0(head(time_breaks, -1), "\u2013", time_breaks[-1], " min"), "Safety exit"),
    pch = c(rep(15, length(time_cols)), 21), col = c(time_cols, "white"),
    pt.bg = c(rep(NA, length(time_cols)), ep$safe), pt.cex = c(rep(1.6, length(time_cols)), 1.1)
  )
})

local({
  png(file.path(figure_dir, "pkgdown-example-scenarios.png"),
    width = 1600, height = 720, res = 200, bg = ep$paper)
  oldpar <- par(no.readonly = TRUE)
  on.exit({ par(oldpar); dev.off() }, add = TRUE)
  metrics <- rbind(
    Median = scenario_summary$median_evac_time,
    Mean = scenario_summary$mean_evac_time,
    Maximum = scenario_summary$max_evac_time
  )
  labels <- c(
    baseline = "Baseline\n1.22 m/s, 16 neighbours",
    slow_walkers = "Slower walkers\n0.75 m/s",
    conservative_routing = "Conservative routing\n8 neighbours, 30% max slope"
  )[scenario_summary$scenario]
  par(mar = c(3.4, 4, 1.2, 0.5), mgp = c(2.4, 0.6, 0), las = 1, bg = ep$paper,
    col.axis = ep$ink, col.lab = ep$ink, fg = ep$rule, cex.axis = 0.8)
  bars <- barplot(metrics, beside = TRUE, col = c(ep$sea, "#7FA9CC", ep$ink),
    border = NA, names.arg = rep("", ncol(metrics)), ylab = "Modeled time (minutes)",
    ylim = c(0, max(metrics, na.rm = TRUE) * 1.15))
  graphics::abline(h = pretty(c(0, max(metrics, na.rm = TRUE))), col = ep$rule, lwd = 0.6)
  barplot(metrics, beside = TRUE, col = c(ep$sea, "#7FA9CC", ep$ink), border = NA,
    names.arg = rep("", ncol(metrics)), add = TRUE, axes = FALSE)
  graphics::mtext(labels, side = 1, at = colMeans(bars), line = 1.7, cex = 0.72, col = ep$ink)
  graphics::legend("topleft", legend = rownames(metrics), fill = c(ep$sea, "#7FA9CC", ep$ink),
    border = NA, bty = "n", cex = 0.75, text.col = ep$ink, horiz = TRUE)
})

if (!is.null(bottlenecks) && !is.null(bottlenecks$high_density_polygons) &&
    nrow(bottlenecks$high_density_polygons) > 0L) {
  local({
    map_device("pkgdown-example-corridors.png")
    oldpar <- par(no.readonly = TRUE)
    on.exit({ par(oldpar); dev.off() }, add = TRUE)
    par(mar = c(2.2, 0.3, 0.3, 0.3), bg = ep$paper)
    plot(dem, ext = focus_extent, col = dem_cols, axes = FALSE, legend = FALSE, mar = NA)
    plot(roads, add = TRUE, col = paste0(ep$ink, "59"), lwd = 0.35)
    plot(terra::vect(result$routes), add = TRUE, col = paste0(ep$sea, "99"), lwd = 0.9)
    plot(bottlenecks$high_density_polygons, add = TRUE, col = ep$hazard, border = ep$hazard)
    plot(result$escape_points, add = TRUE, pch = 21, bg = ep$safe, col = "white", cex = 1.15, lwd = 1.3)
    legend_below(
      legend = c("Modeled routes", "Most-used route cells (top 10%)", "Safety exits"),
      pch = c(NA, 15, 21), lty = c(1, NA, NA), lwd = c(1.5, NA, NA),
      col = c(ep$sea, ep$hazard, "white"), pt.bg = c(NA, NA, ep$safe), pt.cex = c(NA, 1.6, 1.1)
    )
  })
}

# Keep the installed vignettes self-contained as well as the pkgdown site.
static_figure_files <- c(
  "pkgdown-example-inputs.png",
  "pkgdown-example-time.png",
  "pkgdown-example-scenarios.png",
  "pkgdown-example-corridors.png"
)
missing_static_figures <- static_figure_files[
  !file.exists(file.path(figure_dir, static_figure_files))
]
if (length(missing_static_figures) > 0L) {
  stop(
    "Could not generate installed vignette figures: ",
    paste(missing_static_figures, collapse = ", "),
    call. = FALSE
  )
}
invisible(file.copy(
  file.path(figure_dir, static_figure_files),
  data_dir,
  overwrite = TRUE
))
