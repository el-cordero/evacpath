# Summarize a modeled evacuation result

Creates a one-row summary of the modeled distance-to-safety and modeled
evacuation-time outputs returned by
[`run_evacpath()`](https://el-cordero.github.io/evacpath/reference/run_evacpath.md).
Missing optional layers are represented by `NA` rather than causing an
error.

## Usage

``` r
evac_result_summary(result)
```

## Arguments

- result:

  An object returned by
  [`run_evacpath()`](https://el-cordero.github.io/evacpath/reference/run_evacpath.md).

## Value

A one-row data frame with class `evacpath_summary`.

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
evac_result_summary(result)
#> <evacpath_summary>
#> Region: <unspecified>
#> Origins: 2
#> Candidate safety exits: 2
#> Reachable origins: 2
#> Median modeled time: 0.01 min
#> Max modeled time: 0.03 min
#> Walking speed: 1.22 m/s
```
