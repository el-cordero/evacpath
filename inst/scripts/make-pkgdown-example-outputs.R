# Generate the pkgdown example figures and summary tables from packaged data.
# Run this script from the package root after changing the example workflow.
# It routes every road origin in the example window to every candidate exit,
# then repeats that run for three scenarios; expect about 15 minutes.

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
  max_origins = NULL,
  max_destinations = NULL,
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
    "Road origins"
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

# The scenarios use the same origins and exits as the main run, so the
# baseline scenario reproduces the mapped times.
scenario_args <- run_args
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
    "Road origins", "Candidate safety exits", "DEM resolution (m)"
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
    "Road-based origins used for least-cost calculations.",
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

# Figures --------------------------------------------------------------------
# Drawn with ggplot2 and ragg at 7.2 in wide and 200 dpi. The site's typeface,
# Overpass, is used when it is installed or when EVACPATH_FIG_FONT_DIR points
# to overpass-400.ttf and overpass-800.ttf; otherwise the default sans serif.
# When magick is installed, each PNG is reduced to 256 colours, which keeps
# the vignettes (they embed these files) and the package tarball small.
for (pkg in c("ggplot2", "sf", "ragg")) {
  if (!requireNamespace(pkg, quietly = TRUE)) {
    stop("Install ", pkg, " to draw the example figures.", call. = FALSE)
  }
}
library(ggplot2)

fig_font <- local({
  font_dir <- Sys.getenv("EVACPATH_FIG_FONT_DIR")
  has_fonts <- requireNamespace("systemfonts", quietly = TRUE)
  if (has_fonts && nzchar(font_dir) &&
      all(file.exists(file.path(font_dir, c("overpass-400.ttf", "overpass-800.ttf"))))) {
    systemfonts::register_font(
      "Overpass",
      plain = file.path(font_dir, "overpass-400.ttf"),
      bold = file.path(font_dir, "overpass-800.ttf")
    )
  }
  families <- if (has_fonts) {
    c(systemfonts::system_fonts()$family, systemfonts::registry_fonts()$family)
  } else {
    character()
  }
  if ("Overpass" %in% families) "Overpass" else "sans"
})

# Colours follow the package logo and site: navy ink, hazard orange, sea blue
# and safety green. Exits are always green; hazard is always orange.
ep <- list(
  ink = "#14243B", ink2 = "#3A4A5E", muted = "#5B6B7C", sea = "#1F6FA8",
  hazard = "#E0631E", hazard_fill = "#F3B48A", hazard_tint = "#F6E3D3",
  safe = "#4E9A2F", water = "#D3E3EE", land = "#F1F2EF", shade = "#C3CAD0",
  key_border = "#A7B0B8"
)
# Walking time: Lajolla (perceptually uniform), pale = short walk, dark = long.
time_pal <- grDevices::hcl.colors(256, "Lajolla")[24:256]
# Route use: a single-hue blue ramp; light = few routes, dark = many.
use_pal <- grDevices::hcl.colors(256, "Blues 3", rev = TRUE)[70:256]

plot_extent <- ext(669450, 675000, 9223000, 9225000)  # the focus window, trimmed of open sea
zoom_extent <- ext(670600, 673200, 9223015, 9224985)  # part of it, inside the crop edges

as_sf <- function(x) sf::st_as_sf(x)
roads_sf <- as_sf(result$roads)
exits_sf <- as_sf(result$escape_points)
hazard_sf <- as_sf(result$hazard_zone)

fig_png <- function(name, width, height, draw) {
  path <- file.path(figure_dir, name)
  ragg::agg_png(path, width = width, height = height, units = "in", res = 200, background = "white")
  tryCatch(print(draw), finally = grDevices::dev.off())
  if (requireNamespace("magick", quietly = TRUE)) {
    img <- magick::image_quantize(magick::image_read(path), max = 256, dither = FALSE, colorspace = "sRGB")
    magick::image_write(img, path, format = "png", defines = c("png:color-type" = "3"))
  }
  invisible(path)
}

# Basemap: open water from the topobathymetric DEM (elevation <= 0) and land
# with soft hill shading, so safe ground reads as terrain.
basemap_layer <- function(elevation, extent) {
  elevation <- crop(elevation, extent)
  relief <- elevation * 3  # coastal relief is low; exaggerate for shading only
  hill <- shade(
    terrain(relief, "slope", unit = "radians"),
    terrain(relief, "aspect", unit = "radians"),
    angle = 45, direction = 315, normalize = TRUE
  )
  hill <- round(as.matrix(hill, wide = TRUE) / 255 * 6) / 6
  z <- as.matrix(elevation, wide = TRUE)
  light <- grDevices::col2rgb(ep$land)[, 1]
  dark <- grDevices::col2rgb(ep$shade)[, 1]
  k <- ifelse(is.na(hill), 0.5, 0.35 + 0.65 * hill)
  channels <- lapply(1:3, function(i) dark[i] + (light[i] - dark[i]) * k)
  cols <- grDevices::rgb(channels[[1]], channels[[2]], channels[[3]], maxColorValue = 255)
  cols[is.na(z) | z <= 0] <- ep$water
  e <- as.vector(ext(elevation))
  annotation_raster(
    grDevices::as.raster(matrix(cols, nrow = nrow(elevation))),
    xmin = e[1], xmax = e[2], ymin = e[3], ymax = e[4], interpolate = TRUE
  )
}

scale_bar <- function(extent, km = 1) {
  e <- as.vector(extent)
  x1 <- e[2] - 0.025 * (e[2] - e[1])
  x0 <- x1 - km * 1000
  y <- e[3] + 0.06 * (e[4] - e[3])
  list(
    annotate("rect", xmin = x0 - 60, xmax = x1 + 60, ymin = y - 45, ymax = y + 150,
      fill = "white", alpha = 0.75),
    annotate("segment", x = x0, xend = x1, y = y, yend = y, linewidth = 0.6, colour = ep$ink),
    annotate("text", x = (x0 + x1) / 2, y = y + 25, label = paste(km, "km"), vjust = 0,
      size = 7 / .pt, family = fig_font, colour = ep$ink)
  )
}

map_coord <- function(extent) {
  e <- as.vector(extent)
  coord_sf(crs = target_crs, xlim = e[1:2], ylim = e[3:4], expand = FALSE, datum = NA)
}

theme_map <- function() {
  theme_void(base_family = fig_font, base_size = 9) +
    theme(
      legend.position = "bottom",
      legend.title = element_text(size = 8, colour = ep$ink),
      legend.text = element_text(size = 7, colour = ep$ink2),
      legend.key.size = unit(10, "pt"),
      legend.box.spacing = unit(4, "pt"),
      legend.box.just = "bottom",
      legend.margin = margin(0, 0, 0, 0),
      plot.margin = margin(2, 2, 2, 2),
      strip.text = element_text(size = 9, hjust = 0, colour = ep$ink, margin = margin(2, 0, 4, 0))
    )
}

# Exits plus legend keys for the basemap's own colours. The two key-only
# points sit in the map at zero size, so they draw nothing.
exit_and_base_keys <- function(extent, keys = c("Safety exit", "Outside hazard zone", "Water")) {
  centre <- sf::st_sfc(sf::st_point(c(mean(as.vector(extent)[1:2]), mean(as.vector(extent)[3:4]))),
    crs = target_crs)
  extra <- setdiff(keys, "Safety exit")
  key_only <- sf::st_sf(key = extra, geometry = rep(centre, length(extra)))
  key_look <- list(
    shape = c("Safety exit" = 21, "Outside hazard zone" = 22, "Water" = 22),
    fill = c("Safety exit" = ep$safe, "Outside hazard zone" = ep$land, "Water" = ep$water),
    colour = c("Safety exit" = "white", "Outside hazard zone" = ep$key_border, "Water" = ep$key_border),
    size = c("Safety exit" = 2.4, "Outside hazard zone" = 3.4, "Water" = 3.4)
  )
  key_layer <- if (nrow(key_only) > 0L) {
    geom_sf(data = key_only, aes(shape = key), size = 0, stroke = 0, alpha = 0)
  }
  list(
    key_layer,
    geom_sf(data = exits_sf, aes(shape = "Safety exit"), fill = ep$safe, colour = "white",
      size = 1.9, stroke = 0.45),
    scale_shape_manual(
      values = key_look$shape[keys], breaks = keys, name = NULL,
      guide = guide_legend(order = 2, override.aes = list(
        fill = unname(key_look$fill[keys]), colour = unname(key_look$colour[keys]),
        size = unname(key_look$size[keys]), stroke = 0.45, alpha = 1
      ))
    )
  )
}

map_height <- function(extent, width = 7.2, legend_in = 0.55) {
  e <- as.vector(extent)
  width * (e[4] - e[3]) / (e[2] - e[1]) + legend_in
}

# Figure 1: walking time to safety --------------------------------------------
time_sf <- as_sf(result$time_grid)
time_max <- ceiling(max(time_sf$EvacTimeAvg, na.rm = TRUE))

# Shows: Map of modeled walking time to safety: the hazard zone coloured from
# Shows: pale (0 min, at exits) to dark brown (longest walk), roads and the 47
# Shows: safety exits; longest walks lie on the northwest coast.
# Methods:
# 1. Route every road origin to its fastest exit (run_evacpath(), all origins
#    and all exits, 1.22 m/s on level ground, slope-adjusted Tobler times).
# 2. Map each origin's time over the hazard zone with Voronoi polygons
#    (make_evac_polygons(), the result's time_grid).
# 3. Colour by minutes on a continuous Lajolla scale; polygon borders take
#    their fill colour so no seams show.
# 4. Basemap: hill shading of the DEM, and open water where elevation <= 0.
fig_png("pkgdown-example-time.png", 7.2, map_height(plot_extent),
  ggplot() +
    basemap_layer(result$dem, plot_extent) +
    geom_sf(data = time_sf, aes(fill = EvacTimeAvg, colour = EvacTimeAvg), linewidth = 0.2) +
    geom_sf(data = hazard_sf, fill = NA, colour = ep$ink2, linewidth = 0.25, alpha = 0.6) +
    geom_sf(data = roads_sf, colour = "white", linewidth = 0.22, alpha = 0.85) +
    exit_and_base_keys(plot_extent) +
    scale_fill_gradientn(
      colours = time_pal, limits = c(0, time_max), breaks = seq(0, time_max, by = 5),
      na.value = "#8C969F", name = "Walking time to safety (min)",
      guide = guide_colourbar(title.position = "top", order = 1,
        barwidth = unit(2.4, "in"), barheight = unit(0.08, "in"))
    ) +
    scale_colour_gradientn(colours = time_pal, limits = c(0, time_max), na.value = "#8C969F",
      guide = "none") +
    scale_bar(plot_extent) + map_coord(plot_extent) + theme_map()
)

# Figure 2: how the zones become exits ----------------------------------------
zoom_polygon <- as.polygons(zoom_extent, crs = target_crs)
# Facet labels as plotmath: a bold panel letter, then the title.
zone_panels <- c(
  a = 'bold("a")~~"Hazard zone: walks start on its roads"',
  b = 'bold("b")~~"Escape edge: around flood and water"',
  c = 'bold("c")~~"Exits: where roads cross the edge"'
)
in_panel <- function(x, panel) {
  x <- as_sf(crop(x, zoom_polygon))
  x$panel <- factor(zone_panels[[panel]], levels = zone_panels)
  x[, "panel"]
}
escape_water <- erase(result$escape_boundary_zone, result$hazard_zone)
with_what <- function(x, what) {
  x$what <- rep(what, nrow(x))
  x
}
zone_areas <- rbind(
  with_what(in_panel(result$hazard_zone, "a"), "Hazard zone (flooded land)"),
  with_what(in_panel(result$hazard_zone, "b"), "Hazard zone (flooded land)"),
  with_what(in_panel(escape_water, "b"), "Water")  # drawn in the basemap's water colour
)
escape_edge <- as.lines(result$escape_boundary_zone)
zone_lines <- rbind(in_panel(escape_edge, "b"), in_panel(escape_edge, "c"))
zone_lines$what <- "Escape edge"
zone_roads <- do.call(rbind, lapply(names(zone_panels), function(k) in_panel(result$roads, k)))
zone_starts <- in_panel(result$road_points, "a")
zone_exits <- in_panel(result$escape_points, "c")
zone_keys <- c("Walk start", "Safety exit")

# Shows: Three maps of one part of the example: (a) the hazard zone with walk
# Shows: starts on its roads, (b) the escape edge around flooded land and water,
# Shows: (c) safety exits where roads cross that edge.
# Methods:
# 1. Hazard zone and escape zone from prepare_tsunami_zones(); the escape zone
#    adds open water, and make_road_aware_escape_zone() keeps road crossings.
# 2. Escape edge: the boundary of that road-aware escape zone.
# 3. Walk starts: the run's road origins; exits: find_escape_points() on the edge.
# 4. Same basemap as the time map, cropped to a 2.6 km by 2 km window.
fig_png("pkgdown-example-inputs.png", 7.2, 2.4,
  ggplot() +
    basemap_layer(result$dem, zoom_extent) +
    geom_sf(data = zone_areas, aes(fill = what), colour = NA) +
    geom_sf(data = zone_roads, colour = ep$ink2, linewidth = 0.2) +
    geom_sf(data = zone_lines, aes(colour = what), linewidth = 0.55) +
    geom_sf(data = zone_starts, aes(shape = "Walk start"), size = 0.45, colour = ep$ink, stroke = 0) +
    geom_sf(data = zone_exits, aes(shape = "Safety exit"), fill = ep$safe, colour = "white",
      size = 2.1, stroke = 0.45) +
    facet_wrap(~panel, nrow = 1, labeller = label_parsed) +
    scale_fill_manual(
      values = c("Hazard zone (flooded land)" = ep$hazard_fill, "Water" = ep$water),
      breaks = c("Hazard zone (flooded land)", "Water"), name = NULL,
      guide = guide_legend(order = 1, override.aes = list(colour = ep$key_border, linewidth = 0.3))
    ) +
    scale_colour_manual(values = c("Escape edge" = ep$ink), name = NULL,
      guide = guide_legend(order = 2)) +
    scale_shape_manual(
      values = c("Walk start" = 16, "Safety exit" = 21), breaks = zone_keys, name = NULL,
      guide = guide_legend(order = 3, override.aes = list(
        size = c(1.1, 2.4), fill = c(NA, ep$safe), colour = c(ep$ink, "white"), stroke = c(0, 0.45)
      ))
    ) +
    map_coord(zoom_extent) + theme_map() +
    theme(panel.spacing = unit(6, "pt"))
)

# Figure 3: scenarios -----------------------------------------------------------
scenario_labels <- c(
  baseline = "Baseline, 1.22 m/s",
  conservative_routing = "Conservative routing (8 neighbours, 30% max slope)",
  slow_walkers = "Slower walkers, 0.75 m/s"
)
scenario_cols <- c(baseline = ep$ink, conservative_routing = "#B04A8F", slow_walkers = ep$sea)
scenario_lty <- c(baseline = "solid", conservative_routing = "42", slow_walkers = "22")
scenario_points <- sf::st_drop_geometry(comparison$distance_points)
scenario_points <- scenario_points[scenario_points$type == "road", , drop = FALSE]
# Share of all road origins that have reached an exit by each time; origins
# with no route never arrive, so a curve that stops short of 100% shows them.
scenario_curves <- do.call(rbind, lapply(names(scenario_labels), function(s) {
  d <- scenario_points[scenario_points$scenario == s, , drop = FALSE]
  t <- sort(d$time_min[d$reachable %in% TRUE])
  data.frame(scenario = s, time = c(0, t), share = c(0, seq_along(t)) / nrow(d))
}))
scenario_stats <- do.call(rbind, lapply(names(scenario_labels), function(s) {
  d <- scenario_points[scenario_points$scenario == s, , drop = FALSE]
  t <- ifelse(d$reachable %in% TRUE, d$time_min, Inf)
  data.frame(
    scenario = s, n = nrow(d), no_route = sum(!is.finite(t)),
    median = stats::median(t),  # Inf for no route, so those origins count as slowest
    max = max(t[is.finite(t)])
  )
}))
print(scenario_stats)
x_max <- ceiling(max(scenario_stats$max) / 5) * 5
# Extend each curve flat to the right edge so all three end together.
scenario_curves <- rbind(scenario_curves, data.frame(
  scenario = scenario_stats$scenario, time = x_max,
  share = (scenario_stats$n - scenario_stats$no_route) / scenario_stats$n
))
scenario_curves$scenario <- factor(scenario_curves$scenario, levels = names(scenario_labels))
scenario_stats$scenario <- factor(scenario_stats$scenario, levels = names(scenario_labels))
scenario_stats$label <- sprintf(
  "%s: median %.1f min%s", scenario_labels[as.character(scenario_stats$scenario)], scenario_stats$median,
  ifelse(scenario_stats$no_route > 0, sprintf(", %d with no route", scenario_stats$no_route), "")
)
scenario_keys <- stats::setNames(scenario_stats$label, as.character(scenario_stats$scenario))

# Shows: Line chart: walking time across (min), share of walk starts at safety
# Shows: up (0-100%), for baseline, conservative routing and slower walkers;
# Shows: each median is marked and given in the key.
# Methods:
# 1. Run all road origins and all exits under three scenarios with
#    compare_evac_scenarios(): baseline (1.22 m/s), slower walkers (0.75 m/s),
#    conservative routing (8 neighbours, 30% maximum slope).
# 2. For each scenario, the cumulative share of road origins whose fastest
#    route reaches an exit by each time (origins with no route never arrive).
# 3. Median over all origins of each scenario, marked on its curve.
fig_png("pkgdown-example-scenarios.png", 7.2, 3.0,
  ggplot(scenario_curves, aes(time, share, colour = scenario, linetype = scenario)) +
    geom_hline(yintercept = 0.5, colour = "#C9D0D6", linewidth = 0.4) +
    geom_step(linewidth = 0.75, direction = "hv") +
    geom_point(data = scenario_stats, aes(x = median, y = 0.5), size = 1.9, shape = 21,
      fill = "white", stroke = 0.8, show.legend = FALSE) +
    scale_colour_manual(values = scenario_cols, labels = scenario_keys, name = NULL) +
    scale_linetype_manual(values = scenario_lty, labels = scenario_keys, name = NULL) +
    scale_x_continuous(name = "Walking time to safety (min)", limits = c(0, x_max),
      breaks = seq(0, x_max, by = 5), expand = expansion(mult = c(0, 0.01))) +
    scale_y_continuous(name = "Share of walk starts at safety", limits = c(0, 1.0),
      breaks = seq(0, 1, by = 0.25), labels = function(x) paste0(round(100 * x), "%"),
      expand = expansion(mult = c(0, 0.03))) +
    theme_minimal(base_family = fig_font, base_size = 9) +
    theme(
      panel.grid.minor = element_blank(),
      panel.grid.major = element_line(colour = "#E6EAED", linewidth = 0.3),
      axis.title = element_text(colour = ep$ink, size = 9),
      axis.text = element_text(colour = ep$ink2, size = 7),
      axis.ticks = element_line(colour = "#B8C0C7", linewidth = 0.3),
      legend.position = "inside",
      legend.position.inside = c(0.99, 0.05),
      legend.justification = c(1, 0),
      legend.text = element_text(colour = ep$ink, size = 8),
      legend.key.width = unit(26, "pt"),
      legend.key.height = unit(11, "pt"),
      legend.background = element_rect(fill = "white", colour = NA),
      plot.margin = margin(6, 10, 4, 4)
    )
)

# Figure 4: where routes converge --------------------------------------------
# Split every route into its cell-to-cell steps, then count how many routes
# use each step (undirected, once per route).
route_xy <- sf::st_coordinates(result$routes)
route_id <- route_xy[, ncol(route_xy)]
n_xy <- nrow(route_xy)
same_route <- route_id[-1] == route_id[-n_xy]
steps <- data.frame(
  x = route_xy[-n_xy, 1][same_route], y = route_xy[-n_xy, 2][same_route],
  xend = route_xy[-1, 1][same_route], yend = route_xy[-1, 2][same_route],
  route = route_id[-n_xy][same_route]
)
end_a <- paste(round(steps$x * 2), round(steps$y * 2))
end_b <- paste(round(steps$xend * 2), round(steps$yend * 2))
steps$key <- ifelse(end_a < end_b, paste(end_a, end_b), paste(end_b, end_a))
steps <- steps[!duplicated(paste(steps$key, steps$route)), ]
step_use <- table(steps$key)
streets <- steps[!duplicated(steps$key), ]
streets$routes <- as.integer(step_use[streets$key])
streets <- streets[order(streets$routes), ]  # heaviest drawn last
use_breaks <- c(1, 10, 100)[c(1, 10, 100) <= max(streets$routes)]

# Shows: Map of the routes: every street step coloured and sized by how many of
# Shows: the walk starts' fastest routes use it (1 to the maximum), with the
# Shows: hazard zone and safety exits; a few streets carry most routes.
# Methods:
# 1. Keep the fastest route of every road origin from the same run as the
#    time map (run_evacpath(keep_routes = TRUE)).
# 2. Split each route into its cell-to-cell steps and count, for each step,
#    how many routes use it (each route once).
# 3. Colour and line width on a log scale of that count.
fig_png("pkgdown-example-corridors.png", 7.2, map_height(plot_extent),
  ggplot() +
    basemap_layer(result$dem, plot_extent) +
    geom_sf(data = hazard_sf, aes(fill = "Hazard zone"), colour = NA, alpha = 0.85) +
    geom_sf(data = roads_sf, colour = "white", linewidth = 0.25) +
    geom_segment(data = streets, aes(x = x, y = y, xend = xend, yend = yend,
      colour = routes, linewidth = routes), lineend = "round") +
    exit_and_base_keys(plot_extent, keys = "Safety exit") +
    scale_fill_manual(values = c("Hazard zone" = ep$hazard_tint), name = NULL,
      guide = guide_legend(order = 3, override.aes = list(colour = ep$key_border, linewidth = 0.3))) +
    scale_colour_gradientn(
      colours = use_pal, trans = "log10", breaks = use_breaks, labels = format(use_breaks),
      name = "Number of routes using the street",
      guide = guide_colourbar(title.position = "top", order = 1,
        barwidth = unit(2.4, "in"), barheight = unit(0.08, "in"))
    ) +
    scale_linewidth(range = c(0.3, 1.7), trans = "log10", guide = "none") +
    scale_bar(plot_extent) + map_coord(plot_extent) + theme_map()
)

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
