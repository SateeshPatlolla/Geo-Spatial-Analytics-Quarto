# How hexmap works: the four stages of the default layout, as four plots.
# From the deck's R code (SARA2026-code.R).

hexmap_step_plots <- function(election, colours = state_colours, text_size = 21) {
  # A layout is a function of the regions. This one is the default layout, and
  # keeps its result, which has the warp and the place given to each division.
  kept <- NULL
  layout <- layout_hierarchy(state)
  hex <- hexmap(election, function(regions) kept <<- layout(regions))
  tiles <- st_set_geometry(election, kept$tile)            # hexagons before the gaps between states

  states <- election |> group_by(state) |> summarise()
  # More points along straight borders, so that they bend with the warp.
  warped <- st_set_geometry(states, st_make_valid(kept$warp(st_segmentize(st_geometry(states), 20000))))
  outline <- st_union(states)
  to <- st_coordinates(st_centroid(kept$tile))
  moves <- data.frame(x = kept$point[, 1], y = kept$point[, 2], xend = to[, "X"], yend = to[, "Y"])

  # One label for each state, inside its largest polygon.
  labels <- function(x) {
    x |> group_by(state) |> summarise() |> st_cast("MULTIPOLYGON") |> st_cast("POLYGON") |>
      mutate(area = st_area(geometry)) |> group_by(state) |> slice_max(area, n = 1, with_ties = FALSE) |>
      ungroup() |> st_point_on_surface() |> suppressWarnings()
  }
  nudge <- function(p, state, dx = 0, dy = 0) {
    i <- p$state == state
    st_geometry(p)[i] <- st_set_crs(st_geometry(p)[i] + c(dx, dy) * 1000, st_crs(p))
    p
  }
  name_states <- function(p) {
    geom_sf_label(data = p, aes(label = state), size = text_size / .pt, fontface = "bold", colour = ink,
                  fill = "#ffffffd9", linewidth = 0, label.padding = unit(3.5, "pt"), label.r = unit(4, "pt"))
  }

  # Every panel has the same width and height on the ground, around its own middle.
  boxes <- lapply(list(election, c(outline, st_geometry(warped)), kept$tile, hex), st_bbox)
  half <- 1.02 * c(max(sapply(boxes, function(b) b[["xmax"]] - b[["xmin"]])),
                   max(sapply(boxes, function(b) b[["ymax"]] - b[["ymin"]]))) / 2
  panel <- function(i, ...) {
    b <- boxes[[i]]
    ggplot() + list(...) +
      scale_fill_manual(values = colours, guide = "none") +
      coord_sf(xlim = mean(b[c("xmin", "xmax")]) + c(-1, 1) * half[1],
               ylim = mean(b[c("ymin", "ymax")]) + c(-1, 1) * half[2],
               expand = FALSE, datum = NA, clip = "off") +
      theme(plot.margin = margin(0, 0, 0, 0))
  }
  plots <- list(
    panel(1, geom_sf(data = election, aes(fill = state), colour = "white", linewidth = 0.25),
          name_states(labels(states) |> nudge("ACT", 330, -60) |> nudge("TAS", 420))),
    panel(2, geom_sf(data = warped, aes(fill = state), colour = "white", linewidth = 0.5),
          geom_sf(data = outline, fill = NA, colour = "#5c6b63", linewidth = 0.55, linetype = "22"),
          name_states(labels(warped))),
    panel(3, geom_sf(data = tiles, aes(fill = state), colour = "white", linewidth = 0.4, alpha = 0.45),
          geom_segment(data = moves, aes(x, y, xend = xend, yend = yend), colour = ink, linewidth = 0.45,
                       arrow = arrow(length = unit(5, "pt"), type = "closed")),
          geom_point(data = moves, aes(x, y), colour = ink, size = 1.1)),
    panel(4, geom_sf(data = hex, aes(fill = state), colour = "white", linewidth = 0.4),
          name_states(labels(tiles)))
  )
  structure(plots, ratio = half[2] / half[1], moves = moves)
}
