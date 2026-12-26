"""Turn draft.qmd (from convert.py) into the deck's index.qmd.

Usage: python3 -I finalize.py draft.qmd chunks.json header.qmd out.qmd
Sets each chunk's options from what the live deck shows, merges code and
output pairs into one chunk with output-location: fragment, labels the chunks
that plot_steps() reads, and adds the hidden setup chunks.
"""
import json, re, sys

draft, chunks_file, header_file, out = sys.argv[1:]
text = open(draft).read()
chunks = json.load(open(chunks_file))

# Chunks whose code plot_steps() draws, step by step: they are shown, not run.
targets = {21: "ggplot-demo", 23: "geom-sf", 27: "choropleth", 33: "hexmap", 43: "two-maps",
           47: "bivariate-code", 49: "vsup-code", 51: "pixel", 53: "hex-pixel"}
asis = {13, 20, 22, 24, 26, 28, 34, 36, 38, 39, 44, 48, 50, 52, 54}   # chunks that write HTML
not_run = {6, 37, 45}          # install.packages(), and code that a later chunk runs
quiet = {12, 25, 53}              # run for its objects; its printouts are not shown
run_targets = {53}             # the next chunk uses its objects before plot_steps()
static_html = {20: '# The functions of sf by task; highlighted: those in the code on these slides.\n'
                   'cat("```{=html}", readLines("code/sf-functions.html"), "```", sep = "\\n")'}
hidden_before = {
    3: "vector-types-data",
    10: "sikkim-data",
}
hidden_code = {
    "vector-types-data": '''states <- read_sf("data/india-states.gpkg")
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
}''',
    "sikkim-data": '''sikkim_counts <- read.csv("data/census-2011-districts.csv") |>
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
}''',
}

# A shown chunk followed by a hidden one with the same code and a fragment output
# is one chunk with output-location: fragment.
pairs = {i for i in range(len(chunks) - 1)
         if chunks[i]["echo"] and not chunks[i]["has_output"]
         and not chunks[i + 1]["echo"] and chunks[i + 1]["code"] == chunks[i]["code"]
         and "fragment" in chunks[i + 1]["classes"]}
dropped = {i + 1 for i in pairs}


def yaml_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def chunk(i):
    c = chunks[i]
    if i in dropped:
        return ""
    opts = []
    if i in targets:
        opts.append(f"#| label: {targets[i]}")
    if c["echo"]:
        opts.append("#| echo: true")
    if c.get("code_line_numbers"):
        opts.append(f"#| code-line-numbers: {yaml_str(c['code_line_numbers'])}")
    if i in pairs:
        opts.append("#| output-location: fragment")
    if (i in targets and i not in run_targets) or i in not_run:
        opts.append("#| eval: false")
    if i in quiet:
        opts.append("#| output: false")
    if i in asis:
        opts.append("#| results: asis")
    if c.get("size") and i != 36:
        w, h = c["size"]
        opts.append(f"#| fig-width: {w:g}")
        opts.append(f"#| fig-height: {h:g}")
    if i == 54:
        opts += ["#| fig-width: 9.6", "#| fig-height: 8.4"]
    if c.get("alt") and i not in (13, 26, 36, 38) and c["n_plots"]:
        opts.append(f"#| fig-alt: {yaml_str(c['alt'])}")
    extra = [k for k in c["classes"] if k != "fragment" or i - 1 not in pairs]
    if extra and i not in pairs:
        opts.append(f"#| classes: {' '.join(extra)}")
    code = static_html.get(i, c["code"])
    body = "```{r}\n" + ("\n".join(opts) + "\n" if opts else "") + code + "\n```"
    if i in hidden_before:
        name = hidden_before[i]
        body = f"```{{r}}\n#| label: {name}\n{hidden_code[name]}\n```\n\n" + body
    return body


def replace_chunk(m):
    i = int(m.group(1))
    return chunk(i)


text = re.sub(r"```\{r\}\n#\| chunk-id: (\d+)\n.*?\n```", replace_chunk, text, flags=re.S)
text = re.sub(r"\n{3,}", "\n\n", text)

# A markdown image alone in a paragraph would become a captioned figure.
text = re.sub(r"^!\[([^\]]*)\]\(([^)]+)\)\{([^}]*)\}$",
              lambda m: f'![]({m.group(2)}){{{m.group(3)} fig-alt={yaml_str(m.group(1))}}}',
              text, flags=re.M)

open(out, "w").write(open(header_file).read().rstrip("\n") + "\n\n" + text)
print("pairs merged:", sorted(pairs))
