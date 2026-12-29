<section class="ep-hero">
<h1 class="ep-hero-title">How long does it take to walk out of a hazard zone?</h1>
<p class="ep-hero-lede">evacpath traces walking routes along the road network, from points inside a tsunami or flood zone to the nearest way out, and maps the answer in minutes. It runs in R on your own hazard, road and elevation data.</p>
<div class="ep-actions">
<a class="ep-btn ep-btn-go" href="articles/get-started.html">Get started</a>
<a class="ep-btn" href="articles/tsunami-workflow.html">Tsunami workflow</a>
<a class="ep-btn" href="reference/index.html">Browse functions</a>
</div>
<p class="ep-install">Install the development version, which this site documents, with <code>remotes::install_github(&quot;el-cordero/evacpath&quot;)</code>. Version 0.2.0 reaches CRAN in January 2027.</p>
<figure class="ep-map">
<img src="reference/figures/pkgdown-example-time.png" alt="Map of a coastal town and its river, colored by modeled walking time to safety: pale at the exits, darkening to the longest walks on the northwest coast.">
<figcaption>Modeled walking time to safety for the packaged example: every road origin routed to its fastest exit, at 1.22 m/s on level ground. Green points are the exits, where roads leave the hazard zone.</figcaption>
</figure>
</section>

## From hazard zone to safety

`run_evacpath()` does all five steps in one call. Each step is also its own
function, so you can inspect or replace it.

<ol class="ep-route">
<li><h3>Define the zones <a href="reference/prepare_tsunami_zones.html"><code>prepare_tsunami_zones()</code></a></h3><p>Split inundation into the land people start from and an escape boundary that includes the water, so the shoreline is never an exit.</p></li>
<li><h3>Find the exits <a href="reference/find_escape_points.html"><code>find_escape_points()</code></a></h3><p>Every point where a road leaves the escape boundary is a candidate way out.</p></li>
<li><h3>Place people on roads <a href="reference/make_road_origins.html"><code>make_road_origins()</code></a></h3><p>Sample starting points along the roads inside the hazard zone.</p></li>
<li><h3>Route over terrain <a href="reference/calc_min_distance_to_safety.html"><code>calc_min_distance_to_safety()</code></a></h3><p>Find the fastest walking route to an exit along the road network, timing every step for its slope.</p></li>
<li><h3>Map minutes to safety <a href="reference/make_evac_polygons.html"><code>make_evac_polygons()</code></a></h3><p>Map each starting point's walking time across the zone, and mark places with no route to an exit.</p></li>
</ol>

## Try it on the packaged example

```r
remotes::install_github("el-cordero/evacpath")
library(evacpath)

result <- evacpath_example_result(max_origins = 40, max_destinations = 12)
summary(result)
plot_evac_time(result)
```

With your own data, pass a hazard zone, a road layer and a DEM, and set a
projected coordinate system in meters:

```r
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

<div class="ep-note">

The times are modeled, not observed. For each starting point, evacpath keeps
the fastest route to any exit and times it step by step: the walking speed you
set applies on level ground, and slope speeds the walker up or slows them down
following Tobler's hiking function. Starting points that cannot reach an exit
are kept and mapped as having no route.

Read [Modeling assumptions](articles/modeling-assumptions.html) before using
results for planning, and compare walking speeds with
[`compare_evac_scenarios()`](reference/compare_evac_scenarios.html).

</div>

## Going further

- [Tsunami evacuation workflow](articles/tsunami-workflow.html): land and water zones, road insets, bridges and causeways.
- [Using evacpath in a new region](articles/custom-region-example.html): what to check when you bring your own data.
- [Scenario comparison](articles/scenario-comparison.html): how walking speed and routing settings change the result.
- [Bottlenecks and route validation](articles/bottlenecks-validation.html): heavily used corridors, and comparing modeled routes with known ones.
- [Function-by-function diagnostics](articles/diagnostic-example.html): every step of the workflow, checked on its own.

## Cite evacpath

The method is described in Cordero et al. (2025),
[doi:10.1007/s44367-025-00018-y](https://doi.org/10.1007/s44367-025-00018-y).
Routing uses Joseph Lewis's [leastcostpath](https://CRAN.R-project.org/package=leastcostpath).
Run `citation("evacpath")` for the full reference.
