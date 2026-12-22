# Summarize evacuation scenarios

Summarize evacuation scenarios

## Usage

``` r
evac_scenario_summary(comparison)
```

## Arguments

- comparison:

  An `evac_scenario_comparison` object.

## Value

A standardized scenario summary data frame.

## Examples

``` r
dem <- terra::rast(nrows = 7, ncols = 7, xmin = 0, xmax = 7, ymin = 0, ymax = 7,
  vals = 1, crs = "EPSG:3857")
hazard <- terra::as.polygons(terra::crop(dem, terra::ext(1, 6, 1, 6)), dissolve = TRUE)
roads <- terra::vect(matrix(c(0, 3.5, 7, 3.5), ncol = 2, byrow = TRUE),
  type = "lines", crs = "EPSG:3857")
comparison <- compare_evac_scenarios(
  scenarios = list(baseline = list(), slower = list(walking_speed_mps = 0.9)),
  hazard_zone = hazard, roads = roads, dem = dem, grid_resolution = 1,
  road_buffer_m = 0.2, escape_buffer_m = 0.3, final_road_buffer_m = 0.2,
  max_origins = 1, max_destinations = 2, seed = 1
)
#> calculating slope...
#> Applying tobler cost function
#> calculating slope...
#> Applying tobler cost function
evac_scenario_summary(comparison)
#>          scenario origin_count escape_point_count reachable_origin_count
#> baseline baseline            1                  2                      1
#> slower     slower            1                  2                      1
#>          unreachable_origin_count min_time_min median_time_min mean_time_min
#> baseline                        0            0               0             0
#> slower                          0            0               0             0
#>          max_time_min walking_speed_mps    time_method lcp_cost_function
#> baseline            0              1.22 slope_adjusted            tobler
#> slower              0              0.90 slope_adjusted            tobler
#>          lcp_neighbours lcp_crit_slope lcp_max_slope clip_mode notes
#> baseline             16             12            NA    hazard  <NA>
#> slower               16             12            NA    hazard  <NA>
```
