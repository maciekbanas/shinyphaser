# Hedgehog

Collect all six apples to win. Steer around rocks and avoid three badgers and two foxes.
Badgers and foxes chase you within 240 pixels. Foxes move twice as fast
as badgers. Watch for the yellow exclamation mark!
The camera follows the hedgehog across the meadow. You can walk behind trees
and bushes, but you need to steer around their bases.
Move with the arrow keys and press Space for a short speed boost.
Music starts on the first movement key or Space. Press M to mute or unmute
all audio. Collecting an apple plays a short sound, and each enemy sounds
a distinct alert plus a rustle when it first sees the hedgehog.
Choose **Play again** after a win or loss. Requires `shinyalert` in addition
to shinyphaser's dependencies.

From the repository root, after installing shinyphaser:

```r
shiny::runApp("inst/examples/hedgehog")
```

All game artwork lives in this example's `www/` directory. The app registers
it as `hedgehog-assets` explicitly. Keep the entire
example directory together. The package's simpler sample app shares this artwork.

The bundled audio assets are CC0; see [AUDIO-CREDITS.md](AUDIO-CREDITS.md).
