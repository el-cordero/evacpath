# Calculate travel time and distance from origins to the nearest safety exit

For each origin, finds the least-cost route over the conductance surface
to every candidate exit, keeps the best one, and records its length and
walking time. Every origin appears in the output: origins that cannot
reach any exit are kept with `reachable = FALSE` and no time, and
origins that sit on an exit get a time of zero.

## Usage

``` r
calc_min_distance_to_safety(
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
)
```

## Arguments

- cs:

  A `leastcostpath` conductance surface.

- origins:

  Origin points.

- destinations:

  Escape/safety destination points.

- include_destinations:

  Logical. Add destination points with distance and time of zero.

- progress:

  Logical. Print simple progress messages.

- progress_every:

  Integer. Print progress every `n` origins when `progress = TRUE`.

- check_locations:

  Logical passed to
  [`leastcostpath::create_lcp()`](https://rdrr.io/pkg/leastcostpath/man/create_lcp.html).
  The default is `FALSE` for speed after inputs have already been
  projected and cropped.

- return_routes:

  Logical. If `TRUE`, also return the selected route for each reachable
  origin and the unreachable origins.

- walking_speed_mps:

  Walking speed in meters per second on level ground.

- time_method:

  `"slope_adjusted"` (default) or `"constant_speed"`. See Details.

## Value

A point `SpatVector` with one row per origin (`type = "road"`) and, when
`include_destinations = TRUE`, one row per exit (`type = "escape"`).
Columns: `origin_id`, `destination_id` (row of `destinations` that was
chosen), `reachable`, `distance` (route length in map units), `time_min`
(time from the chosen `time_method`), `time_constant_min`,
`time_slope_adjusted_min`, `time_method` and `type`. When
`return_routes = TRUE`, returns a list with `distance_points`, `routes`,
and `unreachable_origins`.

## Details

With `time_method = "slope_adjusted"` (the default) the exit with the
shortest walking time is chosen, and the time accounts for slope: each
step of the route is walked at `walking_speed_mps` multiplied by the
cost function's speed on that step's slope relative to its speed on
level ground. For Tobler's hiking function this means about 1.19 times
the level speed on a gentle 5% descent, 0.70 times on a 10% climb and
half on a 20% climb. `walking_speed_mps` is therefore the speed on level
ground.

With `time_method = "constant_speed"` the exit with the shortest route
length is chosen and time is that length divided by `walking_speed_mps`,
so slope only affects which roads a route follows. This reproduces
versions of evacpath before 0.2.0.

## Examples

``` r
dem <- terra::rast(nrows = 5, ncols = 5, xmin = 0, xmax = 5, ymin = 0, ymax = 5,
  vals = 1, crs = "EPSG:3857")
cs <- make_conductance_surface(dem)
#> calculating slope...
#> Applying tobler cost function
origins <- terra::vect(data.frame(x = 0.5, y = 0.5), geom = c("x", "y"), crs = "EPSG:3857")
destinations <- terra::vect(data.frame(x = 4.5, y = 4.5), geom = c("x", "y"), crs = "EPSG:3857")
calc_min_distance_to_safety(cs, origins, destinations)
#> class       : SpatVector
#> geometry    : points
#> dimensions  : 2, 9  (geometries, attributes)
#> extent      : 0.5, 4.5, 0.5, 4.5  (xmin, xmax, ymin, ymax)
#> coord. ref. : WGS 84 / Pseudo-Mercator (EPSG:3857)
#> names       :   origin_id destination_id reachable distance  time_min time_constant_min time_slope_adj~    time_method   type
#> type        :       <int>          <int>     <lgl>    <num>     <num>             <num>           <num>          <chr>  <chr>
#> values      :           1              1      TRUE  5.65685 0.0772794         0.0772794       0.0772794 slope_adjusted   road
#>               -2147483648              1      TRUE        0         0                 0               0 slope_adjusted escape
```
