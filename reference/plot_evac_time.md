# Plot modeled evacuation time

Areas around origins that could not reach an exit are drawn in grey.

## Usage

``` r
plot_evac_time(result, column = NULL, ...)
```

## Arguments

- result:

  An object returned by
  [`run_evacpath()`](https://el-cordero.github.io/evacpath/reference/run_evacpath.md).

- column:

  Optional modeled-time column to plot.

- ...:

  Passed to
  [`terra::plot()`](https://rspatial.github.io/terra/reference/plot.html).

## Value

The result, invisibly.

## Examples

``` r
dem <- terra::rast(nrows = 7, ncols = 7, xmin = 0, xmax = 7, ymin = 0, ymax = 7,
  vals = 1, crs = "EPSG:3857")
hazard <- terra::as.polygons(terra::crop(dem, terra::ext(1, 6, 1, 6)), dissolve = TRUE)
roads <- terra::vect(matrix(c(0, 3.5, 7, 3.5), ncol = 2, byrow = TRUE),
  type = "lines", crs = "EPSG:3857")
result <- run_evacpath(hazard, roads, dem, grid_resolution = 1,
  road_buffer_m = 0.2, escape_buffer_m = 0.3, final_road_buffer_m = 0.2,
  max_origins = 2, max_destinations = 2, seed = 1)
#> calculating slope...
#> Applying tobler cost function
plot_evac_time(result)
```
