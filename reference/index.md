# Package index

## Run the whole model

One call from hazard zone, roads and elevation to mapped walking time.
Start here, then save the layers you need.

- [`run_evacpath()`](https://el-cordero.github.io/evacpath/reference/run_evacpath.md)
  : Run the full evacuation-path modeling workflow
- [`write_evac_outputs()`](https://el-cordero.github.io/evacpath/reference/write_evac_outputs.md)
  : Write evacpath outputs to disk
- [`evacpath_example_result()`](https://el-cordero.github.io/evacpath/reference/evacpath_example_result.md)
  : Run a compact packaged example

## Check inputs before you run

Catch projection, overlap and geometry problems early.

- [`check_evac_inputs()`](https://el-cordero.github.io/evacpath/reference/check_evac_inputs.md)
  : Check inputs before modeled evacuation analysis
- [`diagnose_evac_model()`](https://el-cordero.github.io/evacpath/reference/diagnose_evac_model.md)
  : Diagnose evacuation-model inputs
- [`has_errors()`](https://el-cordero.github.io/evacpath/reference/has_errors.md)
  : Test whether diagnostics contain errors

## Prepare hazard, road and elevation data

Read and project inputs, threshold inundation, separate land from water
for tsunami zones, and keep artificial edges from becoming exits.

- [`read_spatial()`](https://el-cordero.github.io/evacpath/reference/read_spatial.md)
  : Read a spatial input
- [`prepare_evac_inputs()`](https://el-cordero.github.io/evacpath/reference/prepare_evac_inputs.md)
  : Read and project the core evacuation inputs
- [`prepare_hazard_zone()`](https://el-cordero.github.io/evacpath/reference/prepare_hazard_zone.md)
  : Prepare a hazard zone from an inundation raster
- [`prepare_tsunami_zones()`](https://el-cordero.github.io/evacpath/reference/prepare_tsunami_zones.md)
  : Prepare separate tsunami zones for escape analysis and visualization
- [`clean_roads()`](https://el-cordero.github.io/evacpath/reference/clean_roads.md)
  : Clean a road/pathway network
- [`crop_roads_to_inner_extent()`](https://el-cordero.github.io/evacpath/reference/crop_roads_to_inner_extent.md)
  : Crop roads to an inset extent before escape-point detection
- [`make_road_aware_escape_zone()`](https://el-cordero.github.io/evacpath/reference/make_road_aware_escape_zone.md)
  : Add buffered road corridors to an escape-boundary zone
- [`make_roads_in_zone()`](https://el-cordero.github.io/evacpath/reference/make_roads_in_zone.md)
  : Create a buffered road area inside an inundation or analysis zone
- [`make_region_area()`](https://el-cordero.github.io/evacpath/reference/make_region_area.md)
  : Create a broader analysis region around a study area

## Build the model step by step

The steps
[`run_evacpath()`](https://el-cordero.github.io/evacpath/reference/run_evacpath.md)
performs, in order, for when you need to inspect or replace one of them.

- [`make_evac_grid()`](https://el-cordero.github.io/evacpath/reference/make_evac_grid.md)
  : Create an evacuation grid
- [`find_escape_points()`](https://el-cordero.github.io/evacpath/reference/find_escape_points.md)
  : Identify escape/safety points where roads cross the hazard-zone
  boundary
- [`make_road_mask()`](https://el-cordero.github.io/evacpath/reference/make_road_mask.md)
  : Create a road-constrained analysis mask
- [`make_road_origins()`](https://el-cordero.github.io/evacpath/reference/make_road_origins.md)
  : Create road-based origin points inside the evacuation zone
- [`make_conductance_surface()`](https://el-cordero.github.io/evacpath/reference/make_conductance_surface.md)
  : Create a slope-based conductance surface
- [`calc_min_distance_to_safety()`](https://el-cordero.github.io/evacpath/reference/calc_min_distance_to_safety.md)
  : Calculate travel time and distance from origins to the nearest
  safety exit
- [`calc_evac_time()`](https://el-cordero.github.io/evacpath/reference/calc_evac_time.md)
  : Convert distance to evacuation time
- [`make_evac_polygons()`](https://el-cordero.github.io/evacpath/reference/make_evac_polygons.md)
  : Create evacuation-distance and evacuation-time polygons

## Summarize and map results

- [`evac_result_summary()`](https://el-cordero.github.io/evacpath/reference/evac_result_summary.md)
  : Summarize a modeled evacuation result
- [`plot_evac_inputs()`](https://el-cordero.github.io/evacpath/reference/plot_evac_inputs.md)
  : Plot modeled evacuation inputs
- [`plot_evac_time()`](https://el-cordero.github.io/evacpath/reference/plot_evac_time.md)
  : Plot modeled evacuation time

## Compare scenarios and find bottlenecks

Rerun the model under different walking speeds or routing settings, map
heavily used corridors, and compare modeled routes with known ones.

- [`compare_evac_scenarios()`](https://el-cordero.github.io/evacpath/reference/compare_evac_scenarios.md)
  : Compare evacuation scenarios
- [`evac_scenario_summary()`](https://el-cordero.github.io/evacpath/reference/evac_scenario_summary.md)
  : Summarize evacuation scenarios
- [`plot_evac_scenarios()`](https://el-cordero.github.io/evacpath/reference/plot_evac_scenarios.md)
  : Plot scenario sensitivity
- [`map_evac_bottlenecks()`](https://el-cordero.github.io/evacpath/reference/map_evac_bottlenecks.md)
  : Map modeled evacuation bottlenecks
- [`plot_evac_bottlenecks()`](https://el-cordero.github.io/evacpath/reference/plot_evac_bottlenecks.md)
  : Plot modeled high-use corridors
- [`validate_evac_routes()`](https://el-cordero.github.io/evacpath/reference/validate_evac_routes.md)
  : Validate modeled evacuation routes

## Example data

- [`evacpath_example_files()`](https://el-cordero.github.io/evacpath/reference/evacpath_example_files.md)
  : Locate packaged example files
- [`evacpath_example_inputs()`](https://el-cordero.github.io/evacpath/reference/evacpath_example_inputs.md)
  : Load packaged example inputs

## Lower-level helpers

Kept for compatibility with the original analysis scripts.

- [`calculate_lc_path()`](https://el-cordero.github.io/evacpath/reference/calculate_lc_path.md)
  : Calculate a least-cost path between one origin and one destination
- [`calculate_min_dist()`](https://el-cordero.github.io/evacpath/reference/calculate_min_dist.md)
  : Calculate the minimum path distance from a list of least-cost paths
- [`interpolate_distance_surface()`](https://el-cordero.github.io/evacpath/reference/interpolate_distance_surface.md)
  : Interpolate a distance surface from least-cost distance points

## Package

- [`evacpath`](https://el-cordero.github.io/evacpath/reference/evacpath-package.md)
  [`evacpath-package`](https://el-cordero.github.io/evacpath/reference/evacpath-package.md)
  : evacpath: Least-cost pedestrian evacuation modeling in R
