# Changelog

## evacpath 0.2.0

### Routing fixes (these change modeled times)

- Walking time now accounts for slope. Each route is timed step by step
  at `walking_speed_mps` multiplied by the cost function’s speed on that
  step’s slope relative to level ground, and the exit with the shortest
  walking time is chosen. Earlier versions chose the exit with the
  shortest route length and divided that length by `walking_speed_mps`,
  so slope never affected time and an uphill exit could be chosen over a
  faster one. On the packaged example 393 of 400 origins take longer
  (median 5.35 to 6.23 minutes). Use `time_method = "constant_speed"` in
  [`run_evacpath()`](https://el-cordero.github.io/evacpath/reference/run_evacpath.md)
  or
  [`calc_min_distance_to_safety()`](https://el-cordero.github.io/evacpath/reference/calc_min_distance_to_safety.md)
  to reproduce the old calculation.
- Origins that cannot reach any exit are no longer dropped without
  notice. They stay in `distance_points` with `reachable = FALSE` and no
  time, are always listed in `result$unreachable_origins` (not only with
  `keep_routes = TRUE`), appear as `NA` polygons in the time map, and
  trigger a warning. Previously the map filled their area with
  neighbouring origins’ times.
- An origin in the same cell as an exit now has a time of zero; it was
  previously treated as unreachable from that exit and routed to another
  one.
- With 16, 32 or 48 neighbours, routing steps that jump across a row of
  untraversable cells, for example from one road to an unconnected
  parallel road, are removed
  (`make_conductance_surface(block_gap_jumps = TRUE)`,
  `run_evacpath(lcp_block_gap_jumps = TRUE)`). On the packaged example
  99 of 400 old routes used such a jump.
- [`find_escape_points()`](https://el-cordero.github.io/evacpath/reference/find_escape_points.md)
  returns each exit location once.
- [`prepare_evac_inputs()`](https://el-cordero.github.io/evacpath/reference/prepare_evac_inputs.md)
  and
  [`run_evacpath()`](https://el-cordero.github.io/evacpath/reference/run_evacpath.md)
  now stop when inputs do not share one projected CRS in meters, instead
  of routing in degrees or mixed CRSs.
- `distance_points` gains `origin_id`, `destination_id`, `reachable`,
  `time_min`, `time_constant_min`, `time_slope_adjusted_min` and
  `time_method`; summaries, scenario comparisons and written metadata
  report the time method.

### Other changes

- Fixed `write_evac_outputs(overwrite = FALSE)`: the guard now checks
  every planned spatial layer, not only the manifest, summary and
  metadata files, and names the files that already exist.
- [`plot_evac_time()`](https://el-cordero.github.io/evacpath/reference/plot_evac_time.md)
  now draws rounded time classes instead of a legend of raw values, and
  both plot helpers use the package colours (safety exits in green).
- Added runnable examples for
  [`evac_result_summary()`](https://el-cordero.github.io/evacpath/reference/evac_result_summary.md),
  [`check_evac_inputs()`](https://el-cordero.github.io/evacpath/reference/check_evac_inputs.md),
  [`evac_scenario_summary()`](https://el-cordero.github.io/evacpath/reference/evac_scenario_summary.md),
  the example-data helpers and the plot helpers; replaced an example
  that did not parse.
- Rebuilt the pkgdown site: new home page, function reference grouped by
  task, guides grouped by purpose, and redrawn example figures. The site
  now builds to `docs/`.
- Redrew the example figures from a run that routes every road origin in
  the example window to every candidate exit; the earlier figures used
  40 origins and a 12-exit sample, which overstated times (median 8.5 vs
  6.1 minutes). The figures are now a walking-time map, a three-step
  diagram of how zones become exits, cumulative curves for the scenario
  comparison, and a map of how many routes use each street.
- Reduced the source package from 5.05 MB to 4.18 MB (smaller logo,
  losslessly recompressed example DEM, build exclusions for local
  folders).
- Added CRAN installation instructions, the canonical CRAN package page,
  the CRAN package DOI, and a stable public logo URL to the README.
- Added `lcp_cost_function`, `lcp_neighbours`, `lcp_crit_slope`,
  `lcp_max_slope`, and `lcp_args` controls so
  [`make_conductance_surface()`](https://el-cordero.github.io/evacpath/reference/make_conductance_surface.md)
  and
  [`run_evacpath()`](https://el-cordero.github.io/evacpath/reference/run_evacpath.md)
  expose `leastcostpath` slope-surface assumptions.
- Added opt-in route retention with
  `calc_min_distance_to_safety(return_routes = TRUE)` and
  `run_evacpath(keep_routes = TRUE)`.
- Added
  [`compare_evac_scenarios()`](https://el-cordero.github.io/evacpath/reference/compare_evac_scenarios.md)
  for comparison-ready scenario summaries and combined spatial outputs.
- Added
  [`map_evac_bottlenecks()`](https://el-cordero.github.io/evacpath/reference/map_evac_bottlenecks.md)
  for modeled route-density and high-use corridor mapping.
- Added
  [`diagnose_evac_model()`](https://el-cordero.github.io/evacpath/reference/diagnose_evac_model.md)
  and
  [`has_errors()`](https://el-cordero.github.io/evacpath/reference/has_errors.md)
  for spatial quality assurance and quality control checks.
- Added
  [`validate_evac_routes()`](https://el-cordero.github.io/evacpath/reference/validate_evac_routes.md)
  for buffer-overlap, Hausdorff-distance, and optional
  path-deviation-index comparisons against reference routes.
- Refreshed the pkgdown site with a dark-red navigation theme, visible
  result panels in every guide, and compact static example outputs
  generated from packaged data.
- Added package citation metadata, community policies, cross-platform
  continuous integration, and a repeatable source-archive URI audit.
- Made vignette result figures package-internal so installed guides do
  not depend on build-machine paths.

## evacpath 0.1.1

- Added package website and bug-report URLs.

- Updated the maintainer email address.

- Removed internal paper drafts and legacy reference scripts from the
  public repository.

- Cleaned the diagnostic vignette and its local PDF rendering workflow.

- Added
  [`crop_roads_to_inner_extent()`](https://el-cordero.github.io/evacpath/reference/crop_roads_to_inner_extent.md)
  with separate x/y inset controls for escape-point quality assurance
  and quality control.

- Added
  [`make_road_aware_escape_zone()`](https://el-cordero.github.io/evacpath/reference/make_road_aware_escape_zone.md)
  to combine buffered road corridors with the tsunami escape zone before
  escape points are generated.

- Added `roads_for_escape`, `escape_roads_inset_x_m`,
  `escape_roads_inset_y_m`, `road_aware_escape_zone`,
  `escape_zone_road_buffer_m`, and `escape_zone_crop_buffer_m` arguments
  to
  [`run_evacpath()`](https://el-cordero.github.io/evacpath/reference/run_evacpath.md).

- Added a package-level help page so
  [`?evacpath`](https://el-cordero.github.io/evacpath/reference/evacpath-package.md)
  works after documentation/install.

- Reworked the README and diagnostic example so package documentation is
  place-agnostic.

- Added README figures from the packaged example workflow.

- Removed old compatibility alias documentation and wrappers from the
  public API.

## evacpath 0.1.0.9005

- Added tsunami-specific
  [`prepare_tsunami_zones()`](https://el-cordero.github.io/evacpath/reference/prepare_tsunami_zones.md)
  helper for separate land-only hazard zones and TEZ-plus-water escape
  zones.
- Added
  [`make_roads_in_zone()`](https://el-cordero.github.io/evacpath/reference/make_roads_in_zone.md)
  for reproducing the original buffered-road/inundation area logic.

## evacpath 0.1.0.9000

- Initial package skeleton from evacuation analysis scripts.
