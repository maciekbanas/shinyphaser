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

  # Match the world to the 1600 x 800 grass image at double size.
  game$set_world_bounds(3200, 1600)
  grass <- game$add_image(
    name = "grass",
    url = "hedgehog-assets/terrain/grass.png",
    x = 1600,
    y = 800
  )
  grass$set_scale(2)
  grass$set_depth(-10)

  # Draw bushes above the grass and behind the animals and pickups.
  bushes <- data.frame(
    x = c(110, 190, 610, 1000, 1370, 1520, 1920, 2010, 2640, 3070,
          150, 570, 760, 1170, 1430, 1810, 2170, 2470, 2800, 3080,
          240, 570, 650, 1130, 1390, 1810, 2080, 2420, 2510, 3090),
    y = c(200, 245, 120,  160,  330,  220,  110,  150,  260,  170,
          560, 770, 630,  610,  760,  640,  490,  880,  750,  650,
         1330, 1460, 1410,  980, 1240, 1440, 1180, 1100, 1140, 1510)
  )
  for (i in seq_len(nrow(bushes))) {
    variant <- (i - 1) %% 3 + 1
    bush <- game$add_image(
      name = paste0("bush_", i),
      url = paste0("hedgehog-assets/terrain/bush_", variant, ".png"),
      x = bushes$x[i], y = bushes$y[i]
    )
    bush$set_depth(-5)
  }

  hedgehog <- game$add_sprite(
    name = "hedgehog", url = "hedgehog-assets/sprites/hedgehog_32.png",
    x = 800, y = 440, frame_width = 32, frame_height = 32, frame_count = 5, frame_rate = 6
  )
  hedgehog$set_scale(2)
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
  score_text$set_depth(100)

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
    animal = c("badger", "badger", "badger", "fox"),
    x = c(490, 1120, 2650, 2070),
    y = c(610, 1120, 550, 1000)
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
    enemy$set_scale(2)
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
    enemy
  })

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
    for (enemy in enemies) {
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
