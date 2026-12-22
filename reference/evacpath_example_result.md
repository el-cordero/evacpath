# Run a compact packaged example

Run a compact packaged example

## Usage

``` r
evacpath_example_result(
  max_origins = 100,
  max_destinations = 25,
  seed = 23401,
  walking_speed_mps = 1.22,
  progress = FALSE,
  ...
)
```

## Arguments

- max_origins:

  Maximum sampled road origins.

- max_destinations:

  Maximum candidate safety exits.

- seed:

  Random seed.

- walking_speed_mps:

  Assumed walking speed used for modeled time conversion.

- progress:

  Logical; print route progress.

- ...:

  Additional arguments passed to
  [`run_evacpath()`](https://el-cordero.github.io/evacpath/reference/run_evacpath.md).

## Value

An `evacpath_result`.

## Examples

``` r
# \donttest{
result <- evacpath_example_result(max_origins = 3, max_destinations = 3)
#> calculating slope...
#> Applying tobler cost function
evac_result_summary(result)
#> <evacpath_summary>
#> Region: <unspecified>
#> Origins: 3
#> Candidate safety exits: 3
#> Reachable origins: 3
#> Median modeled time: 17.31 min
#> Max modeled time: 17.89 min
#> Walking speed: 1.22 m/s
# }
```
