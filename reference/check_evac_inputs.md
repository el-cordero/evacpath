# Check inputs before modeled evacuation analysis

Check inputs before modeled evacuation analysis

## Usage

``` r
check_evac_inputs(
  hazard_zone,
  roads,
  dem,
  walking_speed_mps = 1.22,
  road_buffer_m = 2,
  escape_buffer_m = 5,
  final_road_buffer_m = 3,
  grid_resolution = NULL,
  max_origins = NULL,
  max_destinations = NULL
)
```

## Arguments

- hazard_zone:

  Hazard-zone polygon or supported spatial input.

- roads:

  Road/pathway line layer or supported spatial input.

- dem:

  Elevation raster or supported spatial input.

- walking_speed_mps:

  Positive modeled walking speed in meters per second.

- road_buffer_m, escape_buffer_m, final_road_buffer_m:

  Non-negative buffer distances.

- grid_resolution:

  Positive grid resolution or `NULL` for automatic resolution.

- max_origins, max_destinations:

  Positive integer sampling limits or `NULL`.

## Value

A data frame with check status, severity, message, and suggested fix.

## Examples

``` r
dem <- terra::rast(nrows = 7, ncols = 7, xmin = 0, xmax = 7, ymin = 0, ymax = 7,
  vals = 1, crs = "EPSG:3857")
hazard <- terra::as.polygons(terra::crop(dem, terra::ext(1, 6, 1, 6)), dissolve = TRUE)
roads <- terra::vect(matrix(c(0, 3.5, 7, 3.5), ncol = 2, byrow = TRUE),
  type = "lines", crs = "EPSG:3857")
check_evac_inputs(hazard, roads, dem)
#>             check status severity
#> 1     hazard_zone   pass     info
#> 2           roads   pass     info
#> 3             dem   pass     info
#> 4   projected_crs   pass     info
#> 5     dem_overlap   pass     info
#> 6   walking_speed   pass     info
#> 7         buffers   pass     info
#> 8 grid_resolution   pass     info
#> 9 sampling_limits   pass     info
#>                                              message
#> 1              Hazard zone is present and non-empty.
#> 2               Road layer is present and non-empty.
#> 3                                  DEM is available.
#> 4 Inputs use projected coordinate reference systems.
#> 5                      DEM overlaps the hazard zone.
#> 6                         Walking speed is positive.
#> 7                 Buffer distances are non-negative.
#> 8          Grid resolution is positive or automatic.
#> 9     Sampling limits are positive integers or NULL.
#>                                              suggested_fix
#> 1                  Supply a non-empty polygon hazard zone.
#> 2              Supply a non-empty line road/pathway layer.
#> 3                         Supply a raster elevation model.
#> 4 Project all distance-modeling inputs to a CRS in meters.
#> 5                   Use a DEM that covers the hazard zone.
#> 6       Use a positive walking speed in meters per second.
#> 7                       Use non-negative buffer distances.
#> 8                  Use a positive grid resolution or NULL.
#> 9                     Use positive integer limits or NULL.
```
