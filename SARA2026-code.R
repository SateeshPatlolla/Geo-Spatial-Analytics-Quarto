# Visualising Spatial Data in R: the R code of the pictures in the slides
# Emi Tanaka, Australian National University. SARA, 25 December 2026
# Slides: https://emitanaka.org/slides/SARA2026
#
# Run it from the top, in an empty folder: later slides use objects from earlier ones.
# Plots appear as you go; the size of each on its slide is given above it, so give the plot
# window that shape if the text looks crowded. Nothing is saved except the data.
# Two steps take half a minute or more: the hex map of all India and the animation.
# JavaScript draws the 3D earthquakes, the 3D brain and the globe, so they are not here.
#
# Packages:
#   install.packages(c("sf", "ggplot2", "dplyr", "tidyr", "patchwork", "scales", "ggincerta",
#                      "ggrepel", "ggiraph", "ggseg", "remotes"))
#   remotes::install_github("mitchelloharawild/hexmap")
# and, for the last sections only:
#   install.packages(c("magick", "qrcode", "rnaturalearthdata"))
#
# The sources and licences of the data are in data/README.md, next to the slides.


# ---- Get the data ------------------------------------------------------------------------

# Files that are not in data/ yet are downloaded from the slides' folder.
slides_url <- "https://emitanaka.org/slides/SARA2026/"
get_file <- function(file, url = paste0(slides_url, file)) {
  dir.create(dirname(file), recursive = TRUE, showWarnings = FALSE)
  if (!file.exists(file)) download.file(url, file, mode = "wb")
}
for (file in c(
  "data/asia-land.gpkg",
  "data/census-2011-districts.csv",
  "data/india-districts.gpkg",
  "data/india-outline.gpkg",
  "data/india-quakes.csv",
  "data/india-rivers.gpkg",
  "data/india-states.gpkg",
  "data/karnataka-subdistricts.gpkg",
  "data/lok-sabha-2019.gpkg",
  "data/lok-sabha-2024.gpkg",
  "data/new-delhi-roads.gpkg",
  "data/women-internet.csv",
  "data/README.md"
)) get_file(file)


# ---- Setup: packages, colours, theme and shared data -------------------------------------

suppressPackageStartupMessages({
  library(sf)
  library(ggplot2)
  library(dplyr)
  library(hexmap)
  library(ggincerta)
})

options(width = 72, pillar.width = 72, pillar.min_title_chars = 6)

ink <- "#203c34"
cream <- "#f8f6ef"

# ---- Theme --------------------------------------------------------------------
theme_set(
  theme_void(base_size = 17, base_family = "sans") +
    theme(
      text = element_text(colour = ink),
      legend.title = element_text(face = "bold", size = rel(0.85), margin = margin(b = 8)),
      legend.title.position = "top",
      legend.text = element_text(size = rel(0.8)),
      legend.key.height = unit(26, "pt"),
      plot.title = element_text(face = "bold", size = rel(1), margin = margin(b = 8)),
      plot.title.position = "plot",
      strip.text = element_text(face = "bold", size = rel(0.95), margin = margin(4, 0, 8, 0)),
      plot.margin = margin(4, 4, 4, 4)
    )
)
base_fill <- "#e6e1d3"   # India's outline, under maps with gaps

# ---- Legends for ggincerta at slide size --------------------------------------------
# The value-suppressing and bivariate legends are sized by the legend keys.
big_key <- theme(legend.key.width = unit(7, "cm"), legend.key.height = unit(7, "cm"))
# ggincerta 0.2.2 puts these legends' titles right against their numbers. For these
# slides only, wrap the two functions that place them, to leave a gap.
local({
  space <- function(x) unit(x, "mm")
  place <- environment(GuideBivariate$compute_bivariate_layout)$f
  GuideBivariate$compute_bivariate_layout <- function(self, params, elements) {
    l <- place(self, params, elements)
    l$label_gap <- l$label_gap + space(1.5)       # from the colours to the numbers
    l$title_gap <- l$title_gap + space(3)         # from the numbers to the title
    for (side in c("left_anno_w", "bottom_anno_h", "decor_w", "decor_h")) l[[side]] <- l[[side]] + space(4.5)
    l
  }
  draw <- environment(GuideVSUP$draw_vsup_decor)$f
  GuideVSUP$draw_vsup_decor <- function(self, ..., title_uncertainty = "Uncertainty") {
    wedge <- draw(self, ..., title_uncertainty = title_uncertainty)
    for (i in names(wedge$children)) {
      if (identical(wedge$children[[i]]$label, title_uncertainty)) {
        wedge$children[[i]]$x <- wedge$children[[i]]$x + space(8)
      }
    }
    wedge
  }
})

# ---- Data -----------------------------------------------------------------------
# Albers equal-area projection for India (the slides define it again on screen).
india_albers <- "+proj=aea +lat_0=20 +lon_0=80 +lat_1=12 +lat_2=28"

# India's official outline (Survey of India) and the land around it (no borders).
india <- read_sf("data/india-outline.gpkg")
land <- read_sf("data/asia-land.gpkg")

# One deck colour for each Australian state and territory (not the party colours).
state_colours <- c(
  NSW = "#203c34", VIC = "#8fb3a0", QLD = "#be830e", WA = "#4f7f6b",
  SA = "#f1c56d", TAS = "#806423", ACT = "#c9604a", NT = "#d8cba8"
)

# ---- The 2025 Australian federal election: the opening example and the hex maps --
# One row per electoral division (shipped with hexmap), with the winning party
# grouped as Labor, the Coalition (Liberal, LNP and National) and others.
party_colours <- c(Labor = "#e34948", Coalition = "#2a78d6", Other = "#eda100")
party_labels <- c(Labor = "Labor", Coalition = "Coalition",
                  Other = "Greens, independents\nand others")
election <- aus_election_2025 |>
  st_transform(9473) |>  # Australian Albers (GDA2020): equal area
  mutate(party = case_when(
    party == "ALP" ~ "Labor",
    party %in% c("LP", "LNP", "NP") ~ "Coalition",
    .default = "Other"
  ))
party_map <- function(x, legend = "bottom") {
  ggplot(x) +
    geom_sf(aes(fill = party), colour = "white", linewidth = 0.15) +
    scale_fill_manual(values = party_colours, labels = party_labels,
                      breaks = names(party_colours), name = NULL) +
    coord_sf(datum = NA) +
    theme(legend.position = legend, legend.text = element_text(size = rel(0.9)))
}


# ---- Slide 2: 2025 Australian federal election -------------------------------------------

# On the slide this is 10 x 9.2 inches.
party_map(election, legend = "top") +
  theme(legend.text = element_text(size = rel(1.25)),     # a big legend, above the map
        legend.key.width = unit(30, "pt"), legend.key.height = unit(30, "pt"),
        legend.key.spacing.x = unit(14, "pt"),
        legend.margin = margin(b = 14), plot.margin = margin(24, 4, 4, 4))


# ---- Slide 5: Spatial coordinates and dimension ------------------------------------------

# On the slide this is 5 x 5.4 inches.
local({
  outline <- read_sf("data/india-outline.gpkg")
  ggplot(outline) +
    geom_sf(fill = "#cfdccf", colour = ink, linewidth = 0.3) +
    coord_sf(crs = 4326, xlim = c(67, 98), ylim = c(6, 37.6), expand = FALSE) +
    scale_x_continuous(breaks = seq(70, 90, 10)) +
    scale_y_continuous(breaks = seq(10, 30, 10)) +
    theme(panel.grid.major = element_line(colour = "#ddd6c4", linewidth = 0.4),
          axis.text = element_text(colour = "#5b6b63", size = rel(0.8)))
})

# On the slide this is 5 x 4.2 inches.
local({
  brain <- as.data.frame(ggseg::dk()) |>            # an sf data frame
    filter(hemi == "left", view == "lateral")
  lobes <- brain |>
    filter(!is.na(lobe)) |>
    group_by(lobe) |>
    summarise() |>
    st_point_on_surface() |>
    suppressWarnings()
  ggplot(brain) +
    geom_sf(aes(fill = lobe), colour = "white", linewidth = 0.4) +
    geom_sf_text(data = lobes, aes(label = lobe), size = 13 / .pt, colour = ink) +
    scale_fill_manual(values = c(frontal = "#e3a92b", parietal = "#8fb3a0", temporal = "#b9cbbf",
                                 occipital = "#6f9583", insula = "#f1c56d"),
                      na.value = "#e6e1d3", guide = "none") +
    scale_x_continuous(breaks = seq(800, 1300, 100)) +
    theme(panel.grid.major = element_line(colour = "#ddd6c4", linewidth = 0.4),
          axis.text = element_text(colour = "#5b6b63", size = rel(0.8)))
})


# ---- Slide 6: Geometries: point, line and polygon ----------------------------------------

states <- read_sf("data/india-states.gpkg")
rivers <- read_sf("data/india-rivers.gpkg")
quake_points <- read.csv("data/india-quakes.csv") |>
  st_as_sf(coords = c("longitude", "latitude"), crs = 4326)
panel <- function(layer) {
  ggplot() +
    geom_sf(data = land, fill = "#eeeadf", colour = NA) +
    geom_sf(data = india, fill = "#e3ddcc", colour = NA) +
    layer +
    coord_sf(crs = india_albers, xlim = c(67, 98), ylim = c(6, 37.5),
             default_crs = 4326, datum = NA, expand = FALSE) +
    theme(plot.margin = margin(0, 0, 0, 0))
}

# On the slide this is 6 x 6.7 inches.
panel(geom_sf(data = quake_points, colour = "#be830e", size = 0.9, alpha = 0.7))

# On the slide this is 6 x 6.7 inches.
panel(geom_sf(data = rivers, colour = "#2f6f8f", linewidth = 0.7))

# On the slide this is 6 x 6.7 inches.
panel(geom_sf(data = states, fill = "#e3ebe3", colour = ink, linewidth = 0.35))


# ---- Slide 10: sf: a data frame with a geometry column -----------------------------------

library(sf)
india <- read_sf("data/india-outline.gpkg")
districts <- read_sf("data/india-districts.gpkg")
districts


# ---- Slide 11: Join collected data to boundaries -----------------------------------------

sikkim_counts <- read.csv("data/census-2011-districts.csv") |>
  filter(district_code %in% 241:244) |>
  select(district_code, district_name, girls, boys)
sikkim <- districts |>
  filter(district_code %in% 241:244) |>
  st_transform(india_albers) |>
  left_join(sikkim_counts, join_by(district_code)) |>
  mutate(csr = round(1000 * girls / boys))
sikkim_map <- function(fill_layer, label, colour = ink) {
  ggplot(sikkim) +
    fill_layer +
    geom_sf_text(aes(label = {{ label }}), size = 13 / .pt, fontface = "bold",
                 colour = colour, family = "sans") +
    coord_sf(datum = NA, expand = FALSE)
}

# On the slide this is 3.6 x 4.2 inches.
sikkim_map(geom_sf(fill = "#ffffff", colour = ink, linewidth = 0.6), district_code,
           colour = "#806423")

# On the slide this is 3.6 x 4.2 inches.
sikkim_map(list(geom_sf(aes(fill = csr), colour = "white", linewidth = 0.6),
                scale_fill_distiller(palette = "YlOrRd", limits = c(770, 1040),
                                     guide = "none")), csr)


# ---- Slide 12: Joining tables with dplyr -------------------------------------------------

library(dplyr)
places <- tibble(code = c(74, 75, 76),
                 district = c("Karnal", "Panipat",
                              "Sonipat"))
people <- tibble(code = c(75, 76, 77),
                 population = c(1205437, 1450001,
                                1334152))

left_join(places, people, join_by(code))

anti_join(places, people, by = "code")


# ---- Slide 13: Joining requires a shared key ---------------------------------------------

census <- read.csv("data/census-2011-districts.csv")
districts_census <- districts |>
  left_join(census, join_by(district_code))

districts_census |>
  st_drop_geometry() |>
  anti_join(census, join_by(district == district_name)) |>
  select(district, district_name)


# ---- Slide 14: From a table of coordinates to sf -----------------------------------------

quakes <- read.csv("data/india-quakes.csv")
head(quakes, 3)

quakes_sf <- st_as_sf(quakes,
                      coords = c("longitude", "latitude"),
                      crs = 4326)
print(quakes_sf, n = 3)


# ---- Slide 17: ggplot2 constructs plots using a layered grammar of graphics --------------

library(ggplot2)
haryana <- census |>
  filter(state == "Haryana") |>
  mutate(men = 100 * literate_males / males_7plus,
         women = 100 * literate_females / females_7plus)

p <-
  ggplot(haryana, aes(x = men, y = women)) +
    geom_point(aes(size = population / 1e6),
                   colour = "#be830e") +
    geom_text(aes(label = district_name),
                  vjust = -1.2,
                  check_overlap = TRUE) +
    labs(x = "Men who can read and write (%)",
         y = "Women who can read and write (%)",
         size = "Population (millions)")

# With the sizes used on the slide.
# On the slide this is 8.6 x 7.6 inches.
p + list(scale_x_continuous(expand = expansion(mult = 0.1)),
    scale_y_continuous(expand = expansion(mult = 0.08)),
    theme_minimal(base_size = 18),
    theme(text = element_text(colour = ink), panel.grid.minor = element_blank(),
          panel.grid.major = element_line(colour = "#dcd8cc"),
          plot.background = element_blank(), panel.background = element_blank(),
          geom = element_geom(ink = ink, fontsize = 13),
          axis.title.x = element_text(margin = margin(t = 12)),
          axis.title.y = element_text(margin = margin(r = 12)),
          plot.margin = margin(5, 5, 5, 30),
          legend.title = element_text(margin = margin(r = 16)),
          legend.position = "bottom"))


# ---- Slide 18: geom_sf() draws any simple feature ----------------------------------------

india_map <- ggplot() +
  geom_sf(data = india) +
  geom_sf(data = districts,
          fill = "black",
          colour = "white")

india_map

india_map +
  coord_sf(xlim = c(74, 81),
           ylim = c(8, 14))

india_map +
  coord_sf(crs = "+proj=ortho +lat_0=20 +lon_0=80")

# With the sizes used on the slide.
# On the slide this is 8.6 x 8.6 inches.
last_plot() + theme(axis.text = element_text(colour = "#5b6b63", size = rel(1.05)),
    axis.text.x = element_text(margin = margin(t = 8)),
    axis.text.y = element_text(margin = margin(r = 8)),
    panel.grid.major = element_line(colour = "#ddd6c4", linewidth = 0.4))


# ---- Slide 20: Same place, different numbers ---------------------------------------------

places <- st_sfc(st_point(c(77.0063, 28.9875)),  # Sonipat
                 st_point(c(77.2090, 28.6139)),  # New Delhi
                 crs = 4326)  # WGS 84
st_transform(places, 3857)  # Web Mercator
st_transform(places, 4146)  # Kalianpur 1975, on the Everest datum

# On the slide each map is 4.25 x 4.7 inches.
local({
  places <- st_sfc(st_point(c(77.0063, 28.9875)), st_point(c(77.2090, 28.6139)), crs = 4326)
  km <- scales::label_number(scale = 1e-3, big.mark = ",", suffix = " km")
  metres <- function(v) paste(format(round(v), big.mark = ","), "m")
  in_degrees <- function(xy) sprintf("%.4f°E\n%.4f°N", xy[, 1], xy[, 2])
  in_metres <- function(xy) sprintf("x = %s\ny = %s", metres(xy[, 1]), metres(xy[, 2]))
  # Inter is wider than the font svglite measures with, so pad the label box.
  pad <- function(x) gsub("(\n|$)", "\u00a0\u00a0\u00a0\\1", x)
  panel <- function(crs, title, subtitle, numbers, xb, yb, wider, labels = waiver()) {
    xy <- st_coordinates(st_transform(places, crs))
    box <- st_bbox(st_transform(india, crs)) + c(0, 0, wider, 0)
    # The places are close together, so each has a line to its label.
    at <- data.frame(x = xy[, 1], y = xy[, 2],
                     label_x = xy[, 1] + 0.11 * (box[["xmax"]] - box[["xmin"]]),
                     label_y = xy[, 2] + c(0.135, -0.15) * (box[["ymax"]] - box[["ymin"]]),
                     label = pad(paste0(c("Sonipat", "New Delhi"), "\n", numbers(xy))))
    ggplot() +
      geom_sf(data = land, fill = "#eeeadf", colour = NA) +
      geom_sf(data = india, fill = "#cfdccf", colour = NA) +
      geom_segment(data = at, aes(x, y, xend = label_x, yend = label_y), colour = ink, linewidth = 0.5) +
      geom_point(data = at, aes(x, y), shape = 21, size = 3, stroke = 0.9, colour = ink,
                 fill = c("#e3a92b", "#d23a2a")) +
      geom_label(data = at, aes(label_x, label_y, label = label), hjust = 0, size = 16 / .pt,
                 colour = ink, fill = "#ffffffe6", linewidth = 0, lineheight = 1.05,
                 label.padding = unit(6, "pt")) +
      coord_sf(crs = crs, datum = crs, default_crs = crs, xlim = box[c(1, 3)], ylim = box[c(2, 4)]) +
      scale_x_continuous(breaks = xb, labels = labels) +
      scale_y_continuous(breaks = yb, labels = labels) +
      labs(title = title, subtitle = subtitle, x = NULL, y = NULL) +
      theme(panel.grid.major = element_line(colour = "#ddd6c4", linewidth = 0.4),
            axis.text = element_text(colour = "#5b6b63", size = rel(0.8)),
            plot.subtitle = element_text(colour = "#5b6b63", size = rel(0.9), margin = margin(b = 10)))
  }
  patchwork::wrap_plots(
    panel(4326, "WGS 84 longitude and latitude", "EPSG:4326 · degrees east and north",
          in_degrees, c(70, 80, 90), c(10, 20, 30), wider = 3),
    panel(3857, "Web Mercator", "EPSG:3857 · metres from 0°E, 0°N",
          in_metres, c(8e6, 1e7), seq(1e6, 5e6, 1e6), wider = 4e4, km),
    panel(4146, "Kalianpur 1975", "EPSG:4146 · on the Everest datum",
          in_degrees, c(70, 80, 90), c(10, 20, 30), wider = 3),
    nrow = 1
  )
})


# ---- Slide 21: Choropleth map: fill regions by a variable --------------------------------

# On the slide this is 8.8 x 8.6 inches.
# Albers equal-area projection, for India
india_albers <-
  "+proj=aea +lat_0=20 +lon_0=80 +lat_1=12 +lat_2=28"
india <- st_transform(india, india_albers)
districts_census <- districts_census |>
  st_transform(india_albers) |>
  mutate(csr = 1000 * girls / boys)

ggplot() +
  geom_sf(data = india) +
  geom_sf(data = districts_census,
          aes(fill = csr),
          colour = "white",
          linewidth = 0.05) +
  scale_fill_distiller(palette = "YlOrRd") +
  labs(fill = "Girls per\n1,000 boys") +
  geom_sf(data = places[1],  # Sonipat
          colour = "black",
          shape = 1,  # hollow circle
          size = 5,
          stroke = 1.5)


# ---- Slide 23: Land doesn't vote, people do ----------------------------------------------

# On the slide this is 8.4 x 8.8 inches.
party_map(election)

# On the slide this is 9.6 x 4.4 inches.
shares <- election |>
  mutate(area = as.numeric(st_area(geometry))) |>
  st_drop_geometry() |>
  group_by(party) |>
  summarise(seats = n(), area = sum(area)) |>
  mutate(`Share of seats` = seats / sum(seats), `Share of the map` = area / sum(area)) |>
  tidyr::pivot_longer(starts_with("Share"), names_to = "measure", values_to = "share") |>
  mutate(party = factor(party, rev(names(party_colours))),
         measure = factor(measure, c("Share of the map", "Share of seats")))
ggplot(shares, aes(share, measure, fill = party)) +
  geom_col(width = 0.62, colour = cream, linewidth = 1.2) +
  geom_text(aes(label = if_else(share > 0.12, scales::percent(share, accuracy = 1), "")),
            position = position_stack(vjust = 0.5), colour = "white",
            family = "sans", fontface = "bold", size = 26 / .pt) +
  scale_fill_manual(values = party_colours, guide = "none") +
  theme(axis.text.y = element_text(size = rel(1.15), face = "bold", hjust = 1, margin = margin(r = 10)))


# ---- Slide 24: The 2025 Australian election data -----------------------------------------

library(hexmap)  # remotes::install_github("mitchelloharawild/hexmap")
election <- aus_election_2025 |>
  st_transform(9473) |>  # Australian Albers: equal area
  mutate(party = case_when(party == "ALP" ~ "Labor",
                           party %in% c("LP", "LNP", "NP") ~ "Coalition",
                           .default = "Other"))
election


# ---- Slide 25: A hex map in one function call --------------------------------------------

election_hex <- hexmap(election,
                       layout_hierarchy(state))

p <-
  ggplot(election_hex) +
    geom_sf(aes(fill = party), colour = "white") +
    scale_fill_manual("Party",
                      values = c(Labor = "#e34948",
                                 Coalition = "#2a78d6",
                                 Other = "#eda100"))

# With the sizes used on the slide.
# On the slide this is 8.6 x 8.6 inches.
p + theme(legend.title = element_text(size = 23), legend.text = element_text(size = 21),
      legend.key.width = unit(26, "pt"), legend.key.height = unit(30, "pt"))


# ---- Slide 26: Same rows, new geometry: link the two maps --------------------------------

library(ggiraph)
linked_map <- function(x) {
  ggplot(x) +
    geom_sf_interactive(
      aes(fill = party, data_id = division,
          tooltip = paste0(division, " (", state, "): ", party)),
      colour = "white", linewidth = 0.15) +
    scale_fill_manual(values = party_colours, guide = "none") +
    coord_sf(datum = NA)
}
girafe(
  ggobj = patchwork::wrap_plots(linked_map(election), linked_map(election_hex)),
  width_svg = 16, height_svg = 7.6, bg = "transparent",
  options = list(
    opts_hover(css = "fill:#f1c56d;stroke:#203c34;stroke-width:2px;"),
    opts_hover_inv(css = "opacity:0.35;"),
    opts_tooltip(css = paste0(
      "background:#203c34;color:#fff;padding:10px 16px;border-radius:10px;",
      "font-family:Inter,sans-serif;font-size:24px;")),
    opts_sizing(rescale = TRUE),
    opts_toolbar(hidden = c("selection", "zoom", "misc"))
  )
)


# ---- Slide 27: How hexmap works ----------------------------------------------------------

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

# On the slide these four are 24 x 6.3 inches.
patchwork::wrap_plots(hexmap_step_plots(election), nrow = 1)


# ---- Slide 28: Choose a layout -----------------------------------------------------------

# On the slide each map is 4.4 x 5 inches.
layouts <- list(
  "layout_hierarchy()" = hexmap(election, layout_hierarchy(state)),
  "layout_diffusion()" = hexmap(election, layout_diffusion(state)),
  "layout_compact()" = hexmap(election, layout_compact(state)),
  "layout_slice()" = hexmap(election, layout_slice(state))
)
# The same width and height for every map, so that all hexagons are the same size.
boxes <- vapply(layouts, function(hex) as.numeric(st_bbox(hex)), numeric(4))
half <- c(max(boxes[3, ] - boxes[1, ]), max(boxes[4, ] - boxes[2, ])) / 2 * 1.01
layout_panel <- function(hex, title) {
  borders <- hex |> group_by(state) |> summarise()
  box <- as.numeric(st_bbox(hex))
  ggplot(hex) +
    geom_sf(aes(fill = state), colour = "white", linewidth = 0.15) +
    geom_sf(data = borders, fill = NA, colour = "white", linewidth = 0.9) +
    scale_fill_manual(values = state_colours, guide = "none") +
    coord_sf(datum = NA, expand = FALSE, xlim = mean(box[c(1, 3)]) + c(-1, 1) * half[1],
             ylim = mean(box[c(2, 4)]) + c(-1, 1) * half[2]) +
    labs(title = title) +
    theme(plot.title = element_text(hjust = 0.5, size = rel(1.05), margin = margin(b = 8)))
}
patchwork::wrap_plots(Map(layout_panel, layouts, names(layouts)), nrow = 1)


# ---- Slide 29: Now who won? --------------------------------------------------------------

# On the slide this is 18 x 7.8 inches.
counts <- count(st_drop_geometry(election), party)
seat_labels <- setNames(
  paste0(c(Labor = "Labor", Coalition = "Coalition", Other = "Others")[counts$party],
         ": ", counts$n, " seats"),
  counts$party)
side <- function(x, title) {
  party_map(x, legend = "none") + labs(title = title) +
    theme(plot.title = element_text(hjust = 0.5, size = rel(1.2)))
}
patchwork::wrap_plots(side(election, "Geography"), side(election_hex, "Hex map")) +
  patchwork::plot_layout(guides = "collect") &
  scale_fill_manual(values = party_colours, labels = seat_labels,
                    breaks = names(party_colours), name = NULL) &
  theme(legend.position = "bottom", legend.text = element_text(size = rel(1.05)),
        legend.key.spacing.x = unit(36, "pt"))


# ---- Slide 31: Survey estimates come with uncertainty ------------------------------------

internet <- read.csv("data/women-internet.csv")
pcs <- read_sf("data/lok-sabha-2019.gpkg") |>
  st_transform(india_albers) |>
  left_join(internet, join_by(pc_id, constituency)) |>
  mutate(se = (upper - lower) / (2 * 1.96))  # from the 95% interval

# On the slide this is 18 x 6 inches.
iv <- st_drop_geometry(pcs) |>
  filter(!is.na(internet)) |>
  arrange(internet) |>
  mutate(rank = row_number(), widest = rank(-se) <= 12)
named <- c("Secunderabad", "Mumbai North-East", "Chennai South", "Katihar", "Arunachal East")
map_est <- ggplot() +
  geom_sf(data = india, fill = base_fill, colour = NA) +
  geom_sf(data = pcs, aes(fill = internet), colour = NA) +
  geom_sf(data = filter(pcs, constituency %in% iv$constituency[iv$widest]),
          fill = NA, colour = "#be830e", linewidth = 1.4) +
  scale_fill_distiller(palette = "YlGnBu", direction = 1, name = "Women who\nhave used\nthe internet (%)") +
  coord_sf(datum = NA) +
  theme(legend.position = "left")
intervals <- ggplot(iv, aes(rank, internet)) +
  geom_linerange(aes(ymin = lower, ymax = upper), colour = "#b8c4bd", linewidth = 0.55) +
  geom_linerange(data = filter(iv, widest), aes(ymin = lower, ymax = upper),
                 colour = "#be830e", linewidth = 1.1) +
  geom_point(size = 0.7, colour = ink) +
  ggrepel::geom_label_repel(data = filter(iv, constituency %in% named),
                            aes(label = constituency), family = "sans", fontface = "bold",
                            size = 18 / .pt, colour = ink, fill = "#f8f6efdd", label.size = 0,
                            box.padding = 0.7, min.segment.length = 0, seed = 2,
                            nudge_x = c(-120, -260, -250, 60, 20)[match(filter(iv, constituency %in% named)$constituency, named)],
                            nudge_y = c(14, 8, 4, 20, -22)[match(filter(iv, constituency %in% named)$constituency, named)]) +
  scale_y_continuous(labels = function(x) paste0(x, "%"), breaks = seq(0, 100, 20)) +
  labs(x = "Lok Sabha constituencies, from lowest to highest estimate", y = "Women who have used the internet") +
  theme_minimal(base_size = 17, base_family = "sans") +
  theme(text = element_text(colour = ink), panel.grid.minor = element_blank(),
        panel.grid.major.x = element_blank(), axis.text.x = element_blank(),
        plot.background = element_blank(), axis.title = element_text(size = rel(0.9)))
patchwork::wrap_plots(map_est, intervals, widths = c(1, 1.25))


# ---- Slide 32: Two maps, one story? ------------------------------------------------------

# On the slide this is 11 x 6.4 inches.
library(patchwork)
p_est <- ggplot(pcs) +
  geom_sf(data = india) +
  geom_sf(aes(fill = internet), colour = NA) +
  scale_fill_distiller(palette = "YlGnBu",
                       direction = 1,
                       name = "Internet\nuse (%)")
p_se <- ggplot(pcs) +
  geom_sf(data = india) +
  geom_sf(aes(fill = se), colour = NA) +
  scale_fill_fermenter(palette = "Greys",
                       direction = 1,
                       breaks = c(2, 4, 6, 8),
                       name = "Standard\nerror")
p_est | p_se  # patchwork: side by side


# ---- Slide 33: ggincerta: uncertainty layers for ggplot2 ---------------------------------

# On the slide this is 11 x 6.6 inches.
south <- pcs |>
  filter(state %in% c("Karnataka", "Kerala", "Tamil Nadu"))
south_states <- south |> group_by(state) |> summarise()
gallery <- function(p, title) {
  p + geom_sf(data = south_states, fill = NA, colour = "#5c6b63", linewidth = 0.35, inherit.aes = FALSE) +
    coord_sf(datum = NA, expand = FALSE) + labs(title = title) +
    theme(legend.position = "none", plot.title.position = "panel",
          plot.title = element_text(size = 19, hjust = 0.5, margin = margin(b = 10)))
}
patchwork::wrap_plots(
  gallery(ggplot(south) + geom_sf(aes(fill = duo(internet, se)), colour = "white", linewidth = 0.15) +
            scale_fill_bivariate(quantile = TRUE), "Bivariate"),
  gallery(ggplot(south) + geom_sf(aes(fill = duo(internet, se)), colour = "white", linewidth = 0.15) +
            scale_fill_vsup(), "Value-suppressing"),
  gallery(ggplot(south, aes(fill = duo_pixel(internet, se))) +
            geom_sf_pixel(n = 50, distribution = "normal", seed = 2026) +
            scale_fill_pixel(palette = "YlGnBu", direction = 1), "Pixel"),
  nrow = 1
)


# ---- Slide 34: Bivariate choropleth map --------------------------------------------------

p <-
  ggplot(pcs) +
    geom_sf(data = india) +
    geom_sf(aes(fill = duo(internet, se)),
                colour = NA) +
    scale_fill_bivariate(quantile = TRUE,
                         var1_name = "Internet use (%)",
                         var2_name = "Standard error")

# With the sizes used on the slide.
# On the slide this is 9.6 x 7.6 inches.
p + big_key


# ---- Slide 35: Value-suppressing uncertainty palette -------------------------------------

p <-
  ggplot(pcs) +
    geom_sf(data = india) +
    geom_sf(aes(fill = duo(internet, se)),
                colour = NA) +
    scale_fill_vsup(title_value = "Internet use (%)",
                    title_uncertainty = "Standard error")

# With the sizes used on the slide.
# On the slide this is 9.6 x 7.6 inches.
p + big_key + theme(legend.key.width = unit(8.5, "cm"), legend.key.height = unit(8.5, "cm"))


# ---- Slide 36: Pixel map -----------------------------------------------------------------

# On the slide this is 8.6 x 8.4 inches.
south <- pcs |>
  filter(state %in% c("Karnataka", "Kerala",
                      "Tamil Nadu"))

ggplot(south, aes(fill = duo_pixel(internet, se))) +
  geom_sf_pixel(n = 50, seed = 2026,
                distribution = "normal") +
  scale_fill_pixel(palette = "YlGnBu",
                   direction = 1,
                   name = "Internet\nuse (%)")


# ---- Slide 37: hexmap + ggincerta --------------------------------------------------------

pcs_hex <- hexmap(pcs,
                  layout_hierarchy(state))

p <-
  ggplot(pcs_hex,
         aes(fill = duo_pixel(internet, se))) +
    geom_sf_pixel(n = 130, seed = 2026,
                  distribution = "normal") +
    scale_fill_pixel(palette = "YlGnBu",
                     direction = 1,
                     name = "Internet\nuse (%)")

# The last step adds a close-up of Mumbai, where the seats are among the most
# uncertain, in the empty space beside the map: 5.6 hexagons across.
mumbai <- pcs_hex |> filter(grepl("^Mumbai", constituency)) |> st_centroid() |> st_coordinates() |>
  colMeans() |> suppressWarnings()
half <- 2.8 * sqrt(2 * median(as.numeric(st_area(pcs_hex))) / sqrt(3))
window <- list(x = mumbai[["X"]] + c(-0.5, 1.5) * half, y = mumbai[["Y"]] + c(-0.9, 1.1) * half)
close_up <- function(p) {
  zoom <- p + coord_sf(xlim = window$x, ylim = window$y, expand = FALSE, datum = NA) +
    labs(title = "Close-up: Mumbai") +
    theme(legend.position = "none", plot.margin = margin(0, 2, 2, 2),
          plot.title = element_text(size = 14.5, hjust = 0.5, margin = margin(b = 7)),
          panel.background = element_rect(fill = cream, colour = NA),
          panel.border = element_rect(fill = NA, colour = ink, linewidth = 1.4))
  p + annotate("rect", xmin = window$x[1], xmax = window$x[2], ymin = window$y[1], ymax = window$y[2],
               fill = NA, colour = ink, linewidth = 0.9) +
    patchwork::inset_element(zoom, left = 0.69, right = 1, bottom = 0.245, top = 0.615, align_to = "full")
}

# With the sizes used on the slide.
# On the slide this is 9.6 x 8.4 inches.
close_up(p + list(coord_sf(datum = NA, expand = FALSE, clip = "off"),
      theme(plot.margin = margin(4, 184, 4, 0), legend.position = "inside",
            legend.position.inside = c(1.32, 1), legend.justification = c(1, 1))))


# ---- Title slide, the pictures for parts 1 to 4, and the QR code -------------------------

suppressPackageStartupMessages({
  library(sf)
  library(ggplot2)
  library(dplyr)
  library(hexmap)
  library(ggincerta)
})

cream <- "#f8f6ef"
ink <- "#203c34"
india_albers <- "+proj=aea +lat_0=20 +lon_0=80 +lat_1=12 +lat_2=28"

# One deck colour for each of the six zonal councils.
zone_colours <- c(
  North = "#203c34", Central = "#be830e", East = "#8fb3a0",
  West = "#f1c56d", South = "#4f7f6b", Northeast = "#806423"
)

india <- read_sf("data/india-outline.gpkg") |> st_transform(india_albers)
states <- read_sf("data/india-states.gpkg") |> st_transform(india_albers)

# ---- Title background: a choropleth map of women's literacy by district -----------
# The map sits on the right of a 1920 x 1080 canvas, clear of the title text.
bb <- st_bbox(india)
map_h <- 900                                     # pixels for the map's height
scale <- map_h / (bb[["ymax"]] - bb[["ymin"]])
x_right <- 1860                                  # right edge of the map, in pixels
xlim <- c(bb[["xmax"]] - x_right / scale, bb[["xmax"]] + (1920 - x_right) / scale)
ylim <- c(bb[["ymin"]] - (1080 - map_h) / 2 / scale, bb[["ymax"]] + (1080 - map_h) / 2 / scale)

# Literate women as a percentage of women aged 7 and over, Census of India 2011.
literacy <- read_sf("data/india-districts.gpkg") |>
  st_transform(india_albers) |>
  left_join(read.csv("data/census-2011-districts.csv"), by = "district_code") |>
  mutate(female_literacy = 100 * literate_females / females_7plus)

# Sonipat, Haryana, where the talk's host is: a red dot, with the name off the map to
# the left. On the slide it is a map marker, an SVG drawing. Positions are in pixels.
place <- st_sfc(st_point(c(77.0063, 28.9875)), crs = 4326) |> st_transform(india_albers) |> st_coordinates()
to_map <- function(x, y) list(x = place[1] + x / scale, y = place[2] - y / scale)

title_plot <- ggplot() +
  geom_sf(data = india, fill = "#ebe6d8", colour = NA) +     # districts without data
  geom_sf(data = literacy, aes(fill = female_literacy), colour = cream, linewidth = 0.15) +
  geom_sf(data = states, fill = NA, colour = cream, linewidth = 0.6) +
  scale_fill_gradientn(colours = c("#f6e3b4", "#e3a92b", "#8fb3a0", "#4f7f6b", "#203c34"),
                       limits = c(30, 100),
                       breaks = c(40, 60, 80), labels = function(x) paste0(x, "%"),
                       name = "Women who can read and write,\nby district, Census 2011",
                       na.value = "#ebe6d8") +
  annotate("segment", x = to_map(-116, 0)$x, xend = to_map(-20, 0)$x, y = place[2], yend = place[2],
           colour = ink, linewidth = 0.5) +
  annotate("text", x = to_map(-126, 0)$x, y = place[2], label = "Sonipat, Haryana",
           hjust = 1, size = 22 / .pt, fontface = "bold", colour = ink) +
  coord_sf(xlim = xlim, ylim = ylim, expand = FALSE, datum = NA) +
  theme_void() +
  theme(plot.margin = margin(0, 0, 0, 0),
        legend.position = "inside", legend.position.inside = c(0.985, 0.93),
        legend.justification = c(1, 1), legend.direction = "horizontal",
        legend.title.position = "top",
        legend.title = element_text(size = 15, colour = "#44564d", lineheight = 1.15,
                                    margin = margin(b = 6)),
        legend.text = element_text(size = 14, colour = "#44564d"),
        legend.key.width = unit(46, "pt"), legend.key.height = unit(10, "pt"))
# On the slide this is 26.7 x 15 inches.
title_plot +
  annotate("point", x = place[1], y = place[2], shape = 21, size = 8,
           fill = "#d23a2a", colour = "white", stroke = 2)

# ---- Part 1: polygons, lines and points of India, stacked ----------------------------
rivers <- read_sf("data/india-rivers.gpkg") |> st_transform(india_albers)
quakes <- read.csv("data/india-quakes.csv") |>
  st_as_sf(coords = c("longitude", "latitude"), crs = 4326) |>
  st_transform(india_albers)
board_box <- st_bbox(india) + c(-80000, -80000, 80000, 80000)
board_quakes <- st_crop(quakes, board_box) |> suppressWarnings()

centre <- st_coordinates(st_centroid(st_as_sfc(board_box)))
# Oblique view: shear and squash each layer, so it lies flat, then lift it.
iso <- function(x, lift) {
  g <- st_geometry(x) - centre[1, ]
  g <- g * matrix(c(1, 0.3, 0, 0.55), 2) + c(0, lift)  # x + 0.3 y, 0.55 y
  st_set_geometry(x, g) |> st_set_crs(NA)
}
gap <- 1500000
board <- function(lift) iso(st_as_sf(st_as_sfc(board_box)), lift)
part1 <- ggplot() +
  geom_sf(data = board(0), fill = "#ffffffcc", colour = "#b9c7bd", linewidth = 0.5) +
  geom_sf(data = iso(states, 0), aes(fill = zone), colour = "white", linewidth = 0.25) +
  geom_sf(data = board(gap), fill = "#ffffffcc", colour = "#b9c7bd", linewidth = 0.5) +
  geom_sf(data = iso(india, gap), fill = "#eef1ea", colour = NA) +
  geom_sf(data = iso(rivers, gap), colour = "#2f6f8f", linewidth = 0.6) +
  geom_sf(data = board(2 * gap), fill = "#ffffffcc", colour = "#b9c7bd", linewidth = 0.5) +
  geom_sf(data = iso(india, 2 * gap), fill = "#eef1ea", colour = NA) +
  geom_sf(data = iso(board_quakes, 2 * gap), colour = "#be830e", size = 0.7, alpha = 0.8) +
  scale_fill_manual(values = zone_colours, guide = "none") +
  coord_sf(datum = NA, clip = "off") +
  theme_void()
# On the slide this is 11.1 x 9.44 inches.
part1

# ---- Part 2: the child sex ratio by district, the map made in this part -----------------
sex_ratio <- mutate(literacy, csr = 1000 * girls / boys)
part2 <- ggplot() +
  geom_sf(data = india, fill = "#dcd6c6", colour = NA) +     # areas without data
  geom_sf(data = sex_ratio, aes(fill = csr), colour = cream, linewidth = 0.12) +
  geom_sf(data = states, fill = NA, colour = cream, linewidth = 0.55) +
  scale_fill_distiller(palette = "YlOrRd", guide = "none") +
  coord_sf(datum = NA, expand = FALSE) +
  theme_void()
# On the slide this is 10 x 11.4 inches.
part2

# ---- Part 3: Australia's electoral divisions and their hex map, by state ----------------
state_colours <- c(
  NSW = "#203c34", VIC = "#8fb3a0", QLD = "#be830e", WA = "#4f7f6b",
  SA = "#f1c56d", TAS = "#806423", ACT = "#c9604a", NT = "#d8cba8"
)
election <- st_transform(aus_election_2025, 9473)   # Australian Albers (GDA2020)
election_hex <- hexmap(election, layout_hierarchy(state))
part3_map <- function(x) {
  ggplot(x) +
    geom_sf(aes(fill = state), colour = "white", linewidth = 0.15) +
    scale_fill_manual(values = state_colours, guide = "none") +
    coord_sf(datum = NA) +
    theme_void()
}
part3 <- patchwork::wrap_plots(part3_map(election), part3_map(election_hex), ncol = 1) +
  patchwork::plot_annotation(theme = theme_void())
# On the slide this is 6.53 x 12.5 inches.
part3

# ---- Part 4: a pixel map of women's internet use in southern India ----------------------
south <- read_sf("data/lok-sabha-2019.gpkg") |>
  left_join(read.csv("data/women-internet.csv"), by = c("pc_id", "constituency")) |>
  filter(state %in% c("Karnataka", "Kerala", "Tamil Nadu")) |>
  st_transform(india_albers) |>
  mutate(se = (upper - lower) / (2 * 1.96))
part4 <- ggplot(south, aes(fill = duo_pixel(internet, se))) +
  geom_sf_pixel(n = 70, distribution = "normal", seed = 2026) +
  geom_sf(data = south, fill = NA, colour = "white", linewidth = 0.5, inherit.aes = FALSE) +
  scale_fill_pixel(palette = "YlGnBu", direction = 1) +
  coord_sf(datum = NA) +
  theme_void() +
  theme(legend.position = "none")
# On the slide this is 10.6 x 10 inches.
part4

# ---- QR code for the slides -----------------------------------------------------------
url <- "emitanaka.org/slides/SARA2026"
qr <- qrcode::qr_code(paste0("https://", url), ecl = "M")
plot(qr, col = c("white", ink))


# ---- Where to get boundaries for India: the six small maps -------------------------------

suppressPackageStartupMessages({
  library(sf)
  library(dplyr)
  library(ggplot2)
})

ink <- "#203c34"
albers <- "+proj=aea +lat_0=20 +lon_0=80 +lat_1=12 +lat_2=28"
zone_colours <- c(
  North = "#203c34", Central = "#be830e", East = "#8fb3a0",
  West = "#f1c56d", South = "#4f7f6b", Northeast = "#806423"
)

# ---- Draw one small map per source --------------------------------------------------
# On the slide each is 3 x 3 inches.
thumb <- function(p) print(p + theme_void() + theme(plot.margin = margin(0, 0, 0, 0)))

india <- read_sf("data/india-outline.gpkg") |> st_transform(albers)
districts <- read_sf("data/india-districts.gpkg") |> st_transform(albers)
lok_sabha <- read_sf("data/lok-sabha-2024.gpkg") |> st_transform(albers)
karnataka <- read_sf("data/karnataka-subdistricts.gpkg") |> st_transform(albers)
roads <- read_sf("data/new-delhi-roads.gpkg") |> st_transform(albers)

# Survey of India: the official outline.
thumb(ggplot(india) +
        geom_sf(fill = "#cfdccf", colour = ink, linewidth = 0.35) +
        coord_sf(datum = NA))

# Census of India, digitised by DataMeet: 640 districts.
thumb(ggplot() +
        geom_sf(data = india, fill = "#e6e1d3", colour = NA) +
        geom_sf(data = districts, fill = "#ffffff", colour = ink, linewidth = 0.1) +
        coord_sf(datum = NA))

# India Geodata: 543 Lok Sabha constituencies, coloured by zone.
thumb(ggplot() +
        geom_sf(data = india, fill = "#e6e1d3", colour = NA) +
        geom_sf(data = lok_sabha, aes(fill = zone), colour = "white", linewidth = 0.08) +
        scale_fill_manual(values = zone_colours, guide = "none") +
        coord_sf(datum = NA))

# SHRUG: the 179 sub-districts (taluks) of Karnataka.
thumb(ggplot(karnataka) +
        geom_sf(fill = "#f1e8d0", colour = ink, linewidth = 0.12) +
        coord_sf(datum = NA))

# OpenStreetMap (osmdata): roads in central New Delhi, major roads thicker.
roads <- roads |>
  mutate(major = highway %in% c("motorway", "trunk", "primary", "secondary"))
thumb(ggplot() +
        geom_sf(data = filter(roads, !major), colour = "#8a9a92", linewidth = 0.15) +
        geom_sf(data = filter(roads, major), colour = ink, linewidth = 0.45) +
        coord_sf(datum = NA, expand = FALSE))

# Natural Earth (rnaturalearth): coastlines and rivers, a physical map with no borders.
sf_use_s2(FALSE)
box <- st_bbox(c(xmin = 50, xmax = 110, ymin = -5, ymax = 45), crs = 4326)
land <- read_sf("data/asia-land.gpkg")
coast <- rnaturalearthdata::coastline50 |> st_as_sf() |> st_crop(box) |>
  suppressWarnings() |> suppressMessages()
rivers_zip <- tempfile(fileext = ".zip")
download.file(paste0("https://naturalearth.s3.amazonaws.com/10m_physical/",
                     "ne_10m_rivers_lake_centerlines.zip"), rivers_zip, mode = "wb")
rivers <- read_sf(paste0("/vsizip/", rivers_zip)) |>
  filter(featurecla == "River", scalerank <= 6) |>
  st_crop(box) |> suppressWarnings() |> suppressMessages()
sf_use_s2(TRUE)
thumb(ggplot() +
        geom_sf(data = land, fill = "#eeeadf", colour = NA) +
        geom_sf(data = coast, colour = ink, linewidth = 0.2) +
        geom_sf(data = rivers, colour = "#2f6f8f", linewidth = 0.25) +
        coord_sf(crs = albers, datum = NA, expand = FALSE,
                 xlim = c(-1.8e6, 1.85e6), ylim = c(-1.8e6, 1.85e6)))


# ---- Take-home messages: the election map turning into its hex map -----------------------

suppressPackageStartupMessages({
  library(sf)
  library(ggplot2)
  library(dplyr)
  library(hexmap)
})

cream <- "#f8f6ef"
party_colours <- c(Labor = "#e34948", Coalition = "#2a78d6", Other = "#eda100")

# The same data as the slides (code/setup.R), simplified so the morph is quick.
election <- aus_election_2025 |>
  st_transform(9473) |>
  mutate(party = case_when(
    party == "ALP" ~ "Labor",
    party %in% c("LP", "LNP", "NP") ~ "Coalition",
    .default = "Other"
  ))
election_hex <- hexmap(election, layout_hierarchy(state))
geo <- election |> st_simplify(dTolerance = 2000)

# Each division's main shape morphs into its hexagon: both outlines are
# resampled to the same number of points, lined up, and interpolated. Other
# parts of a division, such as islands, fade out as the morph starts.
n_pts <- 120
ring <- function(g) {                          # the exterior ring of the largest part
  parts <- st_cast(st_geometry(g), "POLYGON")
  st_coordinates(parts[which.max(st_area(parts))])[, 1:2]
}
resample <- function(xy, n = n_pts) {
  if (sum(head(xy[, 1], -1) * xy[-1, 2] - xy[-1, 1] * head(xy[, 2], -1)) > 0)
    xy <- xy[nrow(xy):1, ]                     # clockwise
  xy <- xy[c(TRUE, rowSums(diff(xy)^2) > 0), ]  # drop repeated points
  len <- c(0, cumsum(sqrt(rowSums(diff(xy)^2))))
  at <- seq(0, max(len), length.out = n + 1)[-(n + 1)]
  cbind(approx(len, xy[, 1], at)$y, approx(len, xy[, 2], at)$y)
}
line_up <- function(from, to) {                # start `from` where it best matches `to`
  n <- nrow(from)
  cost <- vapply(0:(n - 1), function(k) sum((from[(seq_len(n) + k - 1) %% n + 1, ] - to)^2), 1)
  k <- which.min(cost) - 1
  from[(seq_len(n) + k - 1) %% n + 1, ]
}
pairs <- lapply(seq_len(nrow(geo)), function(i) {
  to <- resample(ring(election_hex[i, ]))
  list(from = line_up(resample(ring(geo[i, ])), to), to = to)
})
islands <- geo |>
  mutate(geometry = Map(function(g) {
    parts <- st_cast(st_sfc(g), "POLYGON")
    st_combine(parts[-which.max(st_area(parts))])[[1]]
  }, geometry) |> st_sfc(crs = st_crs(geo))) |>
  filter(!st_is_empty(geometry))
ease <- function(t) ifelse(t < 0.5, 4 * t^3, 1 - (-2 * t + 2)^3 / 2)
morph_frame <- function(t) {
  shapes <- lapply(pairs, function(p) {
    xy <- (1 - t) * p$from + t * p$to
    st_polygon(list(rbind(xy, xy[1, ])))
  })
  st_sf(party = geo$party, geometry = st_sfc(shapes, crs = st_crs(geo)))
}

# One fixed frame, so the map doesn't jump as its extent changes.
bb <- st_bbox(st_union(st_as_sfc(st_bbox(geo)), st_as_sfc(st_bbox(election_hex))))
draw <- function(shapes, fade = 0) {
  ggplot() +
    geom_sf(data = islands, aes(fill = party), colour = NA, alpha = 1 - fade) +
    geom_sf(data = shapes, aes(fill = party), colour = "white", linewidth = 0.25) +
    scale_fill_manual(values = party_colours, guide = "none") +
    coord_sf(crs = 9473, xlim = bb[c("xmin", "xmax")], ylim = bb[c("ymin", "ymax")],
             expand = FALSE, datum = NA) +
    theme_void() +
    theme(plot.background = element_rect(fill = cream, colour = NA),
          plot.margin = margin(3, 3, 3, 3))
}

n_morph <- 30
steps <- ease(seq(0, 1, length.out = n_morph))
frames <- magick::image_graph(650, 663, res = 130, bg = cream)
print(draw(st_sf(party = geo$party, geometry = st_geometry(geo)), fade = 1))
for (t in steps) print(draw(morph_frame(t), fade = min(1, 3 * t)))
invisible(dev.off())

# Hold each map, then morph: geography, to hex map, hold, and back.
hold <- 30
order <- c(rep(1, hold), 1 + seq_len(n_morph), rep(1 + n_morph, hold), 1 + rev(seq_len(n_morph)))
gif <- frames[order] |>
  magick::image_quantize(max = 64, colorspace = "sRGB", dither = FALSE) |>
  magick::image_animate(fps = 20, optimize = TRUE)
gif


# ---- Take-home messages: the four displays of uncertainty --------------------------------

suppressPackageStartupMessages({
  library(sf)
  library(ggplot2)
  library(dplyr)
  library(hexmap)
  library(ggincerta)
})

ink <- "#203c34"
muted <- "#5b6b63"
cream <- "#f8f6ef"
india_albers <- "+proj=aea +lat_0=20 +lon_0=80 +lat_1=12 +lat_2=28"

# The same data as the slides: the estimate and its standard error, from the 95% interval.
south <- read_sf("data/lok-sabha-2019.gpkg") |>
  left_join(read.csv("data/women-internet.csv"), by = c("pc_id", "constituency")) |>
  filter(state %in% c("Karnataka", "Kerala", "Tamil Nadu")) |>
  st_transform(india_albers) |>
  mutate(se = (upper - lower) / (2 * 1.96))
south_hex <- hexmap(south, layout_hierarchy(state))
outline <- st_union(south)  # so the palest seats don't vanish into the background

# One frame per display, titled, without legends (the slides show them).
frame <- function(p, title, subtitle) {
  p +
    coord_sf(datum = NA) +
    labs(title = title, subtitle = subtitle) +
    theme_void() +
    theme(legend.position = "none",
          plot.title = element_text(face = "bold", size = 25, colour = ink, hjust = 0.5),
          plot.subtitle = element_text(size = 19, colour = muted, hjust = 0.5,
                                       margin = margin(t = 6, b = 12)),
          plot.background = element_rect(fill = cream, colour = NA),
          plot.margin = margin(16, 10, 10, 10))
}
borders <- list(geom_sf(data = outline, fill = NA, colour = "#b8b1a0", linewidth = 0.5,
                        inherit.aes = FALSE))
displays <- list(
  frame(ggplot(south) +
          geom_sf(aes(fill = duo(internet, se)), colour = "white", linewidth = 0.3) +
          borders +
          scale_fill_bivariate(quantile = TRUE),
        "Bivariate", "Estimate and uncertainty in one colour grid"),
  frame(ggplot(south) +
          geom_sf(aes(fill = duo(internet, se)), colour = "white", linewidth = 0.3) +
          borders +
          scale_fill_vsup(),
        "Value-suppressing", "Uncertain seats fade to grey"),
  frame(ggplot(south, aes(fill = duo_pixel(internet, se))) +
          geom_sf_pixel(n = 50, distribution = "normal", seed = 2026) +
          geom_sf(data = south, fill = NA, colour = "white", linewidth = 0.4, inherit.aes = FALSE) +
          borders +
          scale_fill_pixel(palette = "YlGnBu", direction = 1),
        "Pixel", "Uncertain seats look speckled"),
  # As on the "hexmap + ggincerta" slide.
  frame(ggplot(south_hex, aes(fill = duo_pixel(internet, se))) +
          geom_sf_pixel(n = 50, distribution = "normal", seed = 2026) +
          geom_sf(data = south_hex, fill = NA, colour = "white", linewidth = 0.4, inherit.aes = FALSE) +
          scale_fill_pixel(palette = "YlGnBu", direction = 1),
        "Hex map + pixel", "Every seat the same size")
)

# On the slide these four, each 6 x 6 inches, fade into one another.
for (p in displays) print(p)
