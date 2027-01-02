test_that("game examples resolve their own assets when sourced elsewhere", {
  lapply(c("geometry_dash", "hedgehog"), function(name) {
    app_dir <- system.file("examples", name, package = "shinyphaser")
    app_file <- file.path(app_dir, "app.R")
    prefix <- paste0(gsub("_", "-", name), "-assets")
    previous <- shiny::resourcePaths()[prefix]
    withr::defer({
      shiny::removeResourcePath(prefix)
      if (length(previous) && !is.na(previous)) {
        shiny::addResourcePath(prefix, previous)
      }
    }, envir = environment())

    app_env <- new.env(parent = globalenv())
    app <- withr::with_dir(tempdir(), {
      source(app_file, local = app_env)$value
    })
    expect_s3_class(app, "shiny.appobj")
    expect_identical(
      normalizePath(unname(shiny::resourcePaths()[prefix]), winslash = "/"),
      normalizePath(file.path(app_dir, "www"), winslash = "/")
    )
    expect_true(length(list.files(file.path(app_dir, "www"), recursive = TRUE)) > 0)
    if (name == "hedgehog") {
      # Exercise the actual server function so all its browser action blocks
      # are compiled and the five local sounds are registered.
      shiny::testServer(app_env$server, {
        expect_s3_class(music, "Sound")
        expect_s3_class(apple_sound, "Sound")
        expect_s3_class(fox_alert, "Sound")
        expect_s3_class(badger_alert, "Sound")
        expect_s3_class(rustle, "Sound")
        expect_false(game_over)
      })
    }
  })
})

test_that("the hedgehog meadow uses local terrain assets", {
  terrain <- system.file("examples", "hedgehog", "www", "terrain",
                         package = "shinyphaser", mustWork = TRUE)
  map <- jsonlite::read_json(file.path(terrain, "meadow.json"))
  tiles <- unlist(map$layers[[1]]$data)
  expect_length(tiles, map$width * map$height)
  expect_setequal(tiles, vapply(map$tilesets, function(x) x$firstgid, numeric(1)))
  images <- vapply(map$tilesets, function(x) x$image, character(1))
  plants <- c("tree_1.png", paste0("bush_", 1:3, ".png"))
  expect_true(all(file.exists(file.path(terrain, c(images, plants)))))
})


test_that("Hedgehog bundles all local CC0 audio assets", {
  audio_dir <- system.file("examples", "hedgehog", "www", "audio",
                           package = "shinyphaser", mustWork = TRUE)
  files <- c("meadow.ogg", "apple.wav", "badger-alert.wav", "fox-alert.wav",
             "rustle.ogg")
  expect_true(all(file.exists(file.path(audio_dir, files))))
  signatures <- vapply(file.path(audio_dir, files), function(path) {
    rawToChar(readBin(path, "raw", n = 4))
  }, character(1), USE.NAMES = FALSE)
  expect_identical(signatures, c("OggS", "RIFF", "RIFF", "RIFF", "OggS"))
  expect_true(file.exists(file.path(audio_dir, "..", "..", "AUDIO-CREDITS.md")))
  expect_lt(sum(file.info(file.path(audio_dir, files))$size), 2e6)
})
