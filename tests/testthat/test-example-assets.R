test_that("game examples resolve their own assets when sourced elsewhere", {
  lapply(c("geometry_dash", "hedgehog", "swamps_rpg"), function(name) {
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

    app <- withr::with_dir(tempdir(), {
      source(app_file, local = new.env(parent = globalenv()))$value
    })
    expect_s3_class(app, "shiny.appobj")
    expect_identical(
      normalizePath(unname(shiny::resourcePaths()[prefix]), winslash = "/"),
      normalizePath(file.path(app_dir, "www"), winslash = "/")
    )
    expect_true(length(list.files(file.path(app_dir, "www"), recursive = TRUE)) > 0)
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
