library(shiny)
library(shinyphaser)

# Resolve paths from the sourced file, or Shiny's app working directory.
example_dir <- local({
  paths <- vapply(sys.frames(), function(frame) {
    if (is.null(frame$ofile)) "" else as.character(frame$ofile)[1]
  }, character(1))
  paths <- paths[nzchar(paths)]
  if (length(paths)) dirname(normalizePath(tail(paths, 1), mustWork = TRUE)) else getwd()
})
shiny::addResourcePath("hedgehog-assets", file.path(example_dir, "www"))

game <- PhaserGame$new(width = 1500, height = 800)

moves <- c("move_left", "move_right", "move_up", "move_down")

ui <- shiny::tagList(
  game$use_phaser()
)

server <- function(input, output, session) {
  base_speed <- 250
  boost_speed <- 650
  boost_duration <- 1
  game_over <- FALSE
  collected <- character()

  game$set_shiny_session()

  terrain <- "hedgehog-assets/terrain/"
  game$set_world_bounds(3200, 1600)
  game$add_map(
    map_key = "meadow", map_url = paste0(terrain, "meadow.json"),
    tileset_urls = paste0(terrain, "mushroom_swamps_grass_", 1:5, ".png"),
    tileset_names = paste0("grass_", 1:5), layer_name = "terrain"
  )

  bushes <- data.frame(
    x = c(110, 190, 610, 1000, 1370, 1520, 1920, 2010, 2640, 3070,
          150, 570, 760, 1170, 1430, 1810, 2170, 2470, 2800, 3080,
          240, 570, 650, 1130, 1390, 1810, 2080, 2420, 2510, 3090),
    y = c(200, 245, 120,  160,  330,  220,  110,  150,  260,  170,
          560, 770, 630,  610,  760,  640,  490,  880,  750,  650,
         1330, 1460, 1410,  980, 1240, 1440, 1180, 1100, 1140, 1510)
  )
  trees <- data.frame(
    x = c(540, 1230, 1800, 2950, 350, 920, 1420, 2200, 2670),
    base_y = c(550, 480, 535, 610, 1240, 1050, 1500, 1050, 1450)
  )

  # Only the base is solid. Animals can walk behind the foliage.
  add_plant <- function(name, asset, x, base_y, height, width, thickness) {
    art <- game$add_image(name, paste0(terrain, asset, ".png"), x, base_y - height / 2)
    art$set_depth(base_y)
    footprint <- paste0(name, "_footprint")
    game$add_collision_rectangle(footprint, x, base_y - thickness / 2, width, thickness)
    footprint
  }

  footprints <- c(
    vapply(seq_len(nrow(bushes)), function(i) {
      variant <- (i - 1) %% 3 + 1
      add_plant(paste0("bush_", i), paste0("bush_", variant),
                bushes$x[i], bushes$y[i] + 50, 100, c(64, 70, 60)[variant], 20)
    }, character(1)),
    vapply(seq_len(nrow(trees)), function(i) {
      add_plant(paste0("tree_", i), "tree_1", trees$x[i], trees$base_y[i], 400, 64, 24)
    }, character(1))
  )

  # Body sizes use unscaled frames. Depth uses the feet in world pixels.
  place_animal <- function(sprite, name, size, body_height = 8) {
    sprite$set_scale(2)
    # Keep the feet anchored as the body height changes.
    sprite$set_body_size(size / 2, body_height, offset_x = size / 4,
                         offset_y = size - 2 - body_height)
    sprite$set_depth_by_y(offset = size - 4)
    for (footprint in footprints) game$add_collider(name, footprint)
  }

  hedgehog <- game$add_sprite(
    name = "hedgehog", url = "hedgehog-assets/sprites/hedgehog_32.png",
    x = 800, y = 440, frame_width = 32, frame_height = 32, frame_count = 5, frame_rate = 6
  )
  place_animal(hedgehog, "hedgehog", 32)
  hedgehog$follow_camera()
  lapply(moves, function(move) {
    hedgehog$add_animation(
      suffix = move,
      url = paste0("hedgehog-assets/sprites/hedgehog_", move, "_32.png"),
      frame_width = 32,
      frame_height = 32,
      frame_rate = 4
    )
  })
  lapply(moves, function(move) {
    hedgehog$add_animation(
      suffix = paste0("run_", move),
      url = paste0("hedgehog-assets/sprites/hedgehog_run_", move, "_32.png"),
      frame_width = 32,
      frame_height = 32,
      frame_rate = 8
    )
  })

  rocks <- game$add_static_group("rocks", "hedgehog-assets/obstacles/rock.png")
  rock_positions <- data.frame(
    x = c(320, 485, 715, 1080, 1250, 1650, 1940, 2350, 2720, 2900, 2240, 1550, 990, 500),
    y = c(340, 150, 300,  550,  920,  270,  750,  420,  830, 1180, 1300, 1200, 1370, 990)
  )
  for (i in seq_len(nrow(rock_positions))) {
    rocks$create(rock_positions$x[i], rock_positions$y[i], scale = 2)
  }
  game$add_collider(object_one = "hedgehog", group = "rocks")

  apples <- game$add_static_group("apples", "hedgehog-assets/perks/apple_20.png")
  positions <- data.frame(
    x = c(950, 290, 820, 1720, 2490, 2990),
    y = c(350, 720, 1210, 940, 250, 1370)
  )
  total <- nrow(positions)
  for (i in seq_len(total)) {
    apples$create(positions$x[i], positions$y[i], scale = 2)
  }

  score_text <- game$add_text(
    text = paste0("Apples: 0/", total), id = "score_text", x = 30, y = 30
  )

  score_text$set_scroll_factor(0)
  score_text$set_depth(2000)

  finish_game <- function(won, animal = NULL) {
    if (game_over) return()
    game_over <<- TRUE
    session$sendCustomMessage("phaser", list(js = "scene.scene.pause();"))
    shinyalert::shinyalert(
      title = if (won) "You won!" else "Game over",
      text = if (won) "You collected all the apples!" else paste("A", animal, "caught you!"),
      type = if (won) "success" else "error",
      confirmButtonText = "Play again",
      closeOnClickOutside = FALSE,
      callbackR = function(value) session$reload()
    )
  }

  game$add_overlap(
    object_one = "hedgehog", group = "apples", input = input,
    browser_action = browser_actions({ apples$disable() }),
    server_action = function(evt) {
      key <- paste(evt$x2, evt$y2)
      if (game_over || key %in% collected) return()
      collected <<- c(collected, key)
      score_text$set(paste0("Apples: ", length(collected), "/", total))
      if (length(collected) == total) finish_game(TRUE)
    }
  )

  spawns <- data.frame(
    animal = c("badger", "badger", "badger", "fox", "fox"),
    x = c(490, 1120, 2650, 2070, 1060),
    y = c(610, 1120, 550, 1000, 230)
  )
  enemies <- lapply(seq_len(nrow(spawns)), function(i) {
    animal <- spawns$animal[i]
    name <- paste0(animal, "_", i)
    sprite_url <- function(move) {
      paste0("hedgehog-assets/sprites/", animal, "_", move, "_50.png")
    }
    enemy <- game$add_sprite(
      name = name, url = sprite_url("move_left"),
      x = spawns$x[i], y = spawns$y[i],
      frame_width = 50, frame_height = 50, frame_count = 1, frame_rate = 1
    )
    # A fox approaching horizontally must overlap the shorter hedgehog.
    place_animal(enemy, name, 50, body_height = if (animal == "fox") 12 else 8)
    for (move in moves) {
      enemy$add_animation(
        suffix = move,
        url = sprite_url(move),
        frame_width = 50, frame_height = 50, frame_rate = 4
      )
    }
    game$add_collider(object_one = name, group = "rocks")
    game$add_overlap(
      object_one = "hedgehog", object_two = name, input = input,
      server_action = function(evt) finish_game(FALSE, animal)
    )
    if (animal == "fox") {
      enemy$start_approach_on_sight(
        "hedgehog", sight_range = 240, speed = 85, distance = 45,
        check_interval = 100, wander_interval = 1500
      )
    }
    enemy
  })
  badgers <- enemies[spawns$animal == "badger"]

  hedgehog$add_player_controls(
    directions = c("left", "right", "up", "down"), speed = base_speed
  )
  boost_cooldown <- game$add_cooldown("hedgehog_boost", boost_duration * 1000)
  game$add_control("Space", browser_action = browser_actions({
    if (boost_cooldown$ready()) {
      boost_cooldown$trigger()
      hedgehog$play_animation("hedgehog_run", duration = boost_duration * 1000)
      hedgehog$add_player_controls(directions = c("left", "right", "up", "down"), speed = boost_speed)
      game$after(boost_duration * 1000, {
        hedgehog$add_player_controls(
          directions = c("left", "right", "up", "down"),
          speed = base_speed
        )
      })
    }
  }), input = input)

  shiny::observe({
    if (game_over) return()
    shiny::invalidateLater(700, session)
    for (enemy in badgers) {
      dir <- sample(list(c(-1, 0), c(1, 0), c(0, -1), c(0, 1)), 1)[[1]]
      enemy$set_in_motion(
        dir_x = dir[1], dir_y = dir[2],
        speed = sample(c(30, 40, 50), 1),
        distance = sample(c(80, 110, 120, 150), 1), lag = 0
      )
    }
  })
}

shiny::shinyApp(ui, server)
