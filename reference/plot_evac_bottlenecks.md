# Plot modeled high-use corridors

Plot modeled high-use corridors

## Usage

``` r
plot_evac_bottlenecks(bottlenecks, ...)
```

## Arguments

- bottlenecks:

  An object returned by
  [`map_evac_bottlenecks()`](https://el-cordero.github.io/evacpath/reference/map_evac_bottlenecks.md).

- ...:

  Passed to
  [`terra::plot()`](https://rspatial.github.io/terra/reference/plot.html).

## Value

The bottleneck object, invisibly.

## Examples

``` r
template <- terra::rast(nrows = 5, ncols = 5, xmin = 0, xmax = 5, ymin = 0, ymax = 5,
  vals = 1, crs = "EPSG:3857")
routes <- sf::st_sf(
  route = c("a", "b"),
  geometry = sf::st_sfc(
    sf::st_linestring(matrix(c(0.5, 0.5, 4.5, 4.5), ncol = 2, byrow = TRUE)),
    sf::st_linestring(matrix(c(0.5, 4.5, 4.5, 0.5), ncol = 2, byrow = TRUE)),
    crs = 3857
  )
)
plot_evac_bottlenecks(map_evac_bottlenecks(routes = routes, template = template))
```
