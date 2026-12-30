# Hedgehog

Collect all six apples to win. Avoid the badgers and steer around rocks.
Move with the arrow keys and press Space for a short speed boost.
Choose **Play again** after a win or loss. Requires `shinyalert` in addition
to shinyphaser's dependencies.

From the repository root, after installing shinyphaser:

```r
shiny::runApp("inst/examples/hedgehog")
```

All game artwork lives in this example's `www/` directory. The app registers
it as `hedgehog-assets` explicitly. Keep the entire
example directory together. The package's simpler sample app shares this artwork.
