# shinyphaser 0.2.1

You can now resize images and sprites with `set_scale()` and choose the
size of individual group members when you create them. The updated Hedgehog
game puts both features to work in a scrolling meadow. Three advanced
tutorials show how to build the map, make enemies chase the player, and
let characters walk behind trees.

## Scaling and group creation

* Added `set_scale()` to `Image`, `Sprite`, and `StaticSprite`. Pass one
  factor to scale both dimensions or two to adjust width and height
  independently. Sprite collision bodies scale with the artwork (#140).
* Added a positive `scale` argument to `Group$create()` and
  `StaticGroup$create()`. The default of 1 preserves the original size.
* Fixed missing textures by waiting for the image to load before creating
  static group members.

## Breaking change

* Replaced `add_collision_rectangle()` with `add_rectangle()`. Keep the same
  first five arguments and add `visible = FALSE, static = TRUE`. Existing
  collider and overlap calls stay the same.

## Map activation

* Renamed internal visibility helpers to use map terminology. The public
  `activate_map()` interface is unchanged.
* Removed the unused `setNavigationOverlayVisible()` helper and its hardcoded
  references to `realm_character_marker`, `realm_name_label`, and `leave_map`.

## Game examples

* Fixed `start_approach_on_sight()` so wandering and chasing sprites respect
  solid obstacles, including rocks, tree trunks, and bush bases.
* In Hedgehog, collect six apples to win. The camera follows the player
  past rocks, trees, and bushes. Animals can walk behind foliage, but
  the trunks and bush bases block movement.
* Three badgers and two foxes chase the hedgehog within 240 pixels.
  Foxes move twice as fast as badgers.
* Added looping music, apple pickup sounds, and distinct enemy alerts to
  Hedgehog. Press M to mute or unmute.
* Added optional browser actions to `Sprite$start_approach_on_sight()`,
  executed once per entry into sight (for example to play an alert sound).
* Removed the bundled Swamps RPG example. Its gameplay APIs remain available.
* Removed the bundled `simple-map` room demo. **Build a tile map** uses
  the Hedgehog meadow assets.

## Documentation

* Updated the first-game tutorial to double the size of the hedgehog,
  enemies, and apples.
* Rewrote **Build a tile map** around the Hedgehog meadow and moved it
  to **Advanced topics**. The article now copies artwork only when the
  demo runs, so the website can build with older package installations.
* Added illustrated tutorials on enemy pursuit and walking behind trees.

# shinyphaser 0.2.0

This release makes games more responsive by separating browser actions from
server logic and expands the R interface with sound, game saves, map switching,
and richer sprite and collision controls. New game examples and tutorials show
how to build runners, create tile maps, and add interactive scenery and enemies.
Existing apps need to update their event handlers to use the explicit
`browser_action` and `server_action` parameters.

## Breaking changes

* Split event handling into explicit `browser_action` and `server_action`
  parameters. Browser-side calls must now be declared with `browser_actions()`,
  while arbitrary R logic belongs in a server action.
* Replaced the `action` parameter in `add_control()` and the `callback_fun`
  parameter in `add_collider()`, `add_overlap()`, and `add_overlap_end()` with
  explicit action parameters. Move existing R callbacks to `server_action`.
* Removed `run_sample_app()`. Launch the bundled examples with
  `shiny::runApp()` instead.

## Performance improvements

* Reduced high-frequency overlap traffic by keeping immediate actions in the browser and registering server events only when a `server_action` is supplied.
* Added explicit `browser_action` declarations for immediate browser-side overlap and collision reactions.
* Extended browser actions with browser state, cooldowns, restricted conditionals,
  overlap/existence predicates, alerts, semantic events, and immediate key controls.
* Overlaps are edge-triggered by default and notify Shiny only when a
  `server_action` is supplied; sustained handlers can use `mode = "stay"` and
  `interval` throttling.
* Fixed interrupted hit and destruction animations: timers from earlier
  animations no longer return the sprite to idle prematurely.
* Moved sprite movement delays from blocking R sleeps to browser timers.
* Queued sprite physics actions until sprites finish loading so setup calls such as `set_gravity()` are not lost during asynchronous asset initialization.

## New interface features

### PhaserGame

* Added `PhaserGame$add_collision_rectangle()` for placing invisible static
  Arcade Physics bodies that can make selected areas impassable without
  rendering additional scene geometry.
* Added `PhaserGame$save_game()` for persisting application state and live
  Phaser object snapshots to server-side JSON files. Saves default to a
  game-specific directory below `tempdir()` and can also accept an explicitly
  captured snapshot for an immediate disk write.
* Added `PhaserGame$list_saved_games()` for retrieving the available
  server-side saves in newest-first order.
* Added `PhaserGame$load_game()` for reading saved application state and
  optionally restoring captured Phaser object positions, visibility, and active
  state in the running scene.
* Added `gravity_x` and `gravity_y` parameters to `PhaserGame$new()` for configuring Arcade Physics world gravity when a game is created.
* Added `PhaserGame$set_world_bounds()` for configuring Phaser physics world and camera bounds from R.
* Added runtime tilemap switching with `PhaserGame$activate_map()`. Multiple
  maps registered with `PhaserGame$add_map()` are loaded in sequence, and map
  activation updates terrain collision, camera and world bounds, the player
  position, and map-specific scene-object visibility.
* Added `PhaserGame$add_proximity_trigger()` for monitoring when a scene object
  is near a point, optionally showing an HTML element or notifying a Shiny input.

### Sprite

* Added `Sprite$set_body_size()` for frame-relative collision bodies and
  `Sprite$set_depth_by_y()` for automatic browser-side depth ordering.

* Added `Sprite$start_approach_on_sight()` for browser-side wandering, sight
  checks, alerts, and movement toward a target sprite.
* Added `Sprite$set_player_animation_prefix()` for switching the idle and directional movement animation set used by player controls at runtime.
* Added `Sprite$stop_motion()` for immediately cancelling scripted sprite
  movement, including from `browser_actions()`.

### Other scene objects

* Added `show()` and `hide()` methods to `Sprite`, `StaticSprite`, `Group`, and
  `StaticGroup`; these methods also work in `browser_actions()`.
* Added sound support with `PhaserGame$add_sound()` and a new `Sound` API for loading, playing, pausing, resuming, stopping, and configuring audio.
* Added `set_scroll_factor()` helpers for scene objects so HUD-style elements can stay fixed while the camera follows another target.
* Added `set_depth()` helpers for sprites, static sprites, images, rectangles, and text
  to control their rendering order, including when depth is set before an asset
  finishes loading. These methods invisibly return their object for chaining.
* Added camera follow helpers for sprites, images, rectangles, static sprites, and text scene objects so the Phaser camera can move with scene objects.
* Added `StaticSprite$destroy()` for removing static sprites from the Phaser scene.
* Added initial visibility control for text objects via `PhaserGame$add_text(..., visible = FALSE)` and `Text$new(..., visible = FALSE)`.
* Added `Text$show()` and `Text$hide()` helpers for toggling text objects after creation.

## Updates in examples

* Added a Geometry Dash-style runner (`geometry_dash`) with automatic movement,
  jumping, spike obstacles, a finish line, and restart controls.
* Added a compact Swamps RPG exploration example (`swamps_rpg`) with a clearing
  and crypt, a spirit rescue objective, a mushroom and four skeleton warriors,
  combat with hit reactions and knockback, an overlaid life bar, scenery
  footprints and depth ordering, sound, and session-local save/load.
* Organized games and their assets into individual directories under
  `inst/examples`, with launch instructions using `shiny::runApp()`.

## Vignettes and articles

* Added a step-by-step article on building a Geometry Dash-style runner.
* Added a guide explaining when to use browser actions, server actions, or both
  together.
* Added a tile map tutorial.
* Organized articles into "Simple game examples" and "General" sections.

## README

* Added CRAN downloads badge to README.
* Added animated gif example to README.

# shinyphaser 0.1.0

Initial CRAN release.

* Added an R6-based `PhaserGame` API to define `Phaser.js` scenes, sprites, image assets, groups, and rectangle helpers from R.
* Added Shiny/htmltools bindings that render Phaser games in Shiny apps and synchronize game actions from R to JavaScript.
* Added a sample Shiny app, an end-to-end hedgehog example, package documentation, and test coverage for core methods and sprite behavior.
