# How long does it take to walk out of a hazard zone?

evacpath traces walking routes along the road network, from points
inside a tsunami or flood zone to the nearest way out, and maps the
answer in minutes. It runs in R on your own hazard, road and elevation
data.

[Get
started](https://el-cordero.github.io/evacpath/articles/get-started.md)
[Tsunami
workflow](https://el-cordero.github.io/evacpath/articles/tsunami-workflow.md)
[Browse
functions](https://el-cordero.github.io/evacpath/reference/index.md)

Install the development version, which this site documents, with
`remotes::install_github("el-cordero/evacpath")`. Version 0.2.0 reaches
CRAN in January 2027.

![Map of a coastal town and its river, colored by modeled walking time
to safety: pale at the exits, darkening to the longest walks on the
northwest coast.](reference/figures/pkgdown-example-time.png)

Modeled walking time to safety for the packaged example: every road
origin routed to its fastest exit, at 1.22 m/s on level ground. Green
points are the exits, where roads leave the hazard zone.

## From hazard zone to safety

[`run_evacpath()`](https://el-cordero.github.io/evacpath/reference/run_evacpath.md)
does all five steps in one call. Each step is also its own function, so
you can inspect or replace it.

1.  ### Define the zones [`prepare_tsunami_zones()`](https://el-cordero.github.io/evacpath/reference/prepare_tsunami_zones.md)

    Split inundation into the land people start from and an escape
    boundary that includes the water, so the shoreline is never an exit.

2.  ### Find the exits [`find_escape_points()`](https://el-cordero.github.io/evacpath/reference/find_escape_points.md)

    Every point where a road leaves the escape boundary is a candidate
    way out.

3.  ### Place people on roads [`make_road_origins()`](https://el-cordero.github.io/evacpath/reference/make_road_origins.md)

    Sample starting points along the roads inside the hazard zone.

4.  ### Route over terrain [`calc_min_distance_to_safety()`](https://el-cordero.github.io/evacpath/reference/calc_min_distance_to_safety.md)

    Find the fastest walking route to an exit along the road network,
    timing every step for its slope.

5.  ### Map minutes to safety [`make_evac_polygons()`](https://el-cordero.github.io/evacpath/reference/make_evac_polygons.md)

    Map each starting point’s walking time across the zone, and mark
    places with no route to an exit.

## Try it on the packaged example

``` r

remotes::install_github("el-cordero/evacpath")
library(evacpath)

result <- evacpath_example_result(max_origins = 40, max_destinations = 12)
summary(result)
plot_evac_time(result)
```

With your own data, pass a hazard zone, a road layer and a DEM, and set
a projected coordinate system in meters:

``` r

result <- run_evacpath(
  hazard_zone = "hazard_zone.gpkg",
  roads       = "roads.gpkg",
  dem         = "dem.tif",
  target_crs  = "EPSG:32620",
  walking_speed_mps = 1.22
)
write_evac_outputs(result, output_dir = "outputs")
```

## Read the times carefully

The times are modeled, not observed. For each starting point, evacpath
keeps the fastest route to any exit and times it step by step: the
walking speed you set applies on level ground, and slope speeds the
walker up or slows them down following Tobler’s hiking function.
Starting points that cannot reach an exit are kept and mapped as having
no route.

Read [Modeling
assumptions](https://el-cordero.github.io/evacpath/articles/modeling-assumptions.md)
before using results for planning, and compare walking speeds with
[`compare_evac_scenarios()`](https://el-cordero.github.io/evacpath/reference/compare_evac_scenarios.md).

## Going further

- [Tsunami evacuation
  workflow](https://el-cordero.github.io/evacpath/articles/tsunami-workflow.md):
  land and water zones, road insets, bridges and causeways.
- [Using evacpath in a new
  region](https://el-cordero.github.io/evacpath/articles/custom-region-example.md):
  what to check when you bring your own data.
- [Scenario
  comparison](https://el-cordero.github.io/evacpath/articles/scenario-comparison.md):
  how walking speed and routing settings change the result.
- [Bottlenecks and route
  validation](https://el-cordero.github.io/evacpath/articles/bottlenecks-validation.md):
  heavily used corridors, and comparing modeled routes with known ones.
- [Function-by-function
  diagnostics](https://el-cordero.github.io/evacpath/articles/diagnostic-example.md):
  every step of the workflow, checked on its own.

## Cite evacpath

The method is described in Cordero et al. (2025),
[doi:10.1007/s44367-025-00018-y](https://doi.org/10.1007/s44367-025-00018-y).
Routing uses Joseph Lewis’s
[leastcostpath](https://CRAN.R-project.org/package=leastcostpath). Run
`citation("evacpath")` for the full reference.
