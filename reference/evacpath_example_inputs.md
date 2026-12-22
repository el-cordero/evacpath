# Load packaged example inputs

Load packaged example inputs

## Usage

``` r
evacpath_example_inputs(target_crs = "EPSG:32748", prepare = TRUE, ...)
```

## Arguments

- target_crs:

  Projected target CRS used when `prepare = TRUE`.

- prepare:

  Logical; prepare tsunami zones and clean the road layer.

- ...:

  Passed to
  [`clean_roads()`](https://el-cordero.github.io/evacpath/reference/clean_roads.md)
  when `prepare = TRUE`.

## Value

Named list containing files and loaded spatial inputs.

## Examples

``` r
inputs <- evacpath_example_inputs(prepare = FALSE)
names(inputs)
#> [1] "files"      "dem"        "roads"      "inundation" "target_crs"
```
