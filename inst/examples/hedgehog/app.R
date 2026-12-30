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

  grass <- game$add_image(
    name = "grass",
    url = "hedgehog-assets/terrain/grass.png",
    x = 800,
    y = 300
  )
  grass$set_scale(2)

  hedgehog <- game$add_sprite(
    name = "hedgehog", url = "hedgehog-assets/sprites/hedgehog_32.png",
    x = 120, y = 300, frame_width = 32, frame_height = 32, frame_count = 5, frame_rate = 6
  )
  hedgehog$set_scale(2)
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
  rocks$create(320, 340, scale = 2)
  rocks$create(485, 150, scale = 2)
  rocks$create(715, 300, scale = 2)
  game$add_collider(object_one = "hedgehog", group = "rocks")

  apples <- game$add_static_group("apples", "hedgehog-assets/perks/apple_20.png")
  positions <- data.frame(
    x = c(250, 820, 700, 140, 480, 900),
    y = c(120, 180, 460, 520, 300, 80)
  )
  total <- nrow(positions)
  for (i in seq_len(total)) {
    apples$create(positions$x[i], positions$y[i], scale = 2)
  }

  score_text <- game$add_text(
    text = paste0("Apples: 0/", total), id = "score_text", x = 30, y = 30
  )

  finish_game <- function(won) {
    if (game_over) return()
    game_over <<- TRUE
    session$sendCustomMessage("phaser", list(js = "scene.scene.pause();"))
    shinyalert::shinyalert(
      title = if (won) "You won!" else "Game over",
      text = if (won) "You collected all the apples!" else "A badger caught you!",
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

  spawns <- data.frame(x = c(420, 650, 950, 950), y = c(550, 80, 240, 550))
  badgers <- lapply(seq_len(nrow(spawns)), function(i) {
    name <- paste0("badger_", i)
    badger <- game$add_sprite(
      name = name, url = "hedgehog-assets/sprites/badger_move_left_50.png",
      x = spawns$x[i], y = spawns$y[i],
      frame_width = 50, frame_height = 50, frame_count = 1, frame_rate = 1
    )
    badger$set_scale(2)
    for (move in moves) {
      badger$add_animation(
        suffix = move,
        url = paste0("hedgehog-assets/sprites/badger_", move, "_50.png"),
        frame_width = 50, frame_height = 50, frame_rate = 4
      )
    }
    game$add_collider(object_one = name, group = "rocks")
    game$add_overlap(
      object_one = "hedgehog", object_two = name, input = input,
      server_action = function(evt) finish_game(FALSE)
    )
    badger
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
    for (badger in badgers) {
      dir <- sample(list(c(-1, 0), c(1, 0), c(0, -1), c(0, 1)), 1)[[1]]
      badger$set_in_motion(
        dir_x = dir[1], dir_y = dir[2],
        speed = sample(c(30, 40, 50), 1),
        distance = sample(c(80, 110, 120, 150), 1), lag = 0
      )
    }
  })
}

shiny::shinyApp(ui, server)
