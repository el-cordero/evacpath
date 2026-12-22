## R CMD check results

0 errors | 0 warnings | 1 note

* `R CMD check --as-cran evacpath_0.2.0.tar.gz` (2026-12-21, R 4.5.3,
  aarch64 Linux) passed examples (including `\donttest`), tests, vignette
  rebuilding and the PDF and HTML manuals.
* The one NOTE is CRAN incoming feasibility recording the maintainer email
  change from elvin.cordero1@upr.edu to elvin.cordero@seamountgeo.com.
* The check machine's network blocked external URL checks and the time
  server, which produced additional local-only NOTEs; these are not package
  issues.

## Release candidate verification

* Source archive: `evacpath_0.2.0.tar.gz` (4.2 MB).
* Test suite: all tests pass, including a regression test for the
  `write_evac_outputs()` overwrite guard.

## Resubmission

This version updates the existing CRAN package and addresses CRAN feedback by:

* fixing routing so that walking time accounts for slope and the fastest exit is
  chosen, origins that cannot reach an exit are reported instead of dropped,
  and routes cannot jump between unconnected roads (this changes modeled times;
  `time_method = "constant_speed"` reproduces the earlier calculation);

* spelling out quality assurance and quality control in DESCRIPTION;
* adding method references to DESCRIPTION using CRAN's requested DOI and URL format;
* adding small executable examples for exported functions in the Rd files;
* restoring graphical parameters after changes in the README figure script and vignette;
* adding the public GitHub repository and issue-tracker URLs;
* adding a public pkgdown documentation site;
* updating the maintainer email address to elvin.cordero@seamountgeo.com;
* exposing additional `leastcostpath` slope-surface controls;
* adding scenario comparison, bottleneck mapping, model diagnostics, and
  route-validation workflows.

## Reverse dependencies

There are no known reverse dependencies.
