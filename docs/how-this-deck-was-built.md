# How this deck was built, and how to reuse it

Reference notes for reusing the ideas of this project in other presentations.
Written 26 December 2026.

## 1. Context

- **Goal:** rebuild `index.qmd` so that it renders the same as Emi Tanaka's live deck
  *Visualising Spatial Data in R* (SARA, 25 December 2026):
  <https://emitanaka.org/slides/SARA2026/>.
- **The starting `index.qmd` was a simpler reconstruction** (custom.scss theme, 5
  fragments, no 3D or JavaScript). It is kept as `tools/index.qmd.before-rebuild`.
- **The live deck's source `.qmd` is not published.** What is published: the rendered
  HTML, `styles.css`, `title-page.css`, `js/*.js`, `images/*`, `fonts/*`, `data/*` and
  `SARA2026-code.R` (the R code of every plot).
- **Result:** all 38 slides match the live deck in slide ids, classes, backgrounds,
  fragments, code-line steps, plot steps and alt text. Headless-Chrome screenshots
  of matching slides look identical. The one leftover difference (a plain `.cell`
  wrapper div on 14 slides) has no visible effect.

## 2. Files in this project

| Path | What it is |
|---|---|
| `index.qmd` | The deck source |
| `styles.css`, `title-page.css` | All the slide design (from the live deck), loaded after the ANU theme |
| `after-body.html` | Scripts for the explanation boxes and the code-to-plot links, plus the English/Hindi toggle |
| `code/slide-helpers.R` | Rewritten helpers: inline SVG plots, `plot_steps()`, `plots_at_steps()`, `demo_table()` |
| `code/08-hexmap-steps.R` | `hexmap_step_plots()`, from `SARA2026-code.R` |
| `code/sf-functions.html` | The sf functions table, saved from the live deck |
| `js/` | 3D earthquakes, 3D brain, CRS globe, d3, Hindi text, language toggle |
| `images/`, `fonts/` | Static pictures and the Inter and Noto Sans Devanagari web fonts |
| `_extensions/anuopensci/anu-light/` | ANU revealjs theme (`quarto add anuopensci/quarto-anu-revealjs`) |
| `data/` | Downloaded by the first chunk from the slides' folder |
| `tools/` | The scripts used to rebuild the deck (section 5) |
| `custom.scss`, `images/morph.gif`, `images/title-bg.png` | Left over from the old version; not used |

**Render:** `quarto render index.qmd` takes about 3 minutes (the hex map of India and
the pixel maps are slow). Packages are in the project's renv library. Run
`renv::snapshot()` to record them in `renv.lock`.

## 3. Reusable techniques

### 3.1 Deck setup (YAML)

```yaml
format:
  anu-light-revealjs:            # theme from the extension
    width: 1920
    height: 1080
    transition: none
    code-copy: false
    code-line-numbers: false     # switched on per chunk
    css: [title-page.css, styles.css]
    include-after-body: after-body.html
    resources: [images/, js/, fonts/, SARA2026-code.R]
title-slide-attributes:
  data-background-image: images/title-choropleth.svg
  data-background-size: cover
date: 2026-12-25
date-format: "Do MMMM YYYY [@ SARA, Online]"   # free text in [ ]
execute:
  echo: false
```

- A logo as the subtitle: `subtitle: "![Australian National University](path/to/logo.png)"`.
- Per-slide attributes go on the heading:
  `## Today {#outline data-background-image="images/today-map.svg" data-background-size="cover"}`.
  `data-footer="false"` hides the footer on one slide.

### 3.2 Plots inlined as SVG (`code/slide-helpers.R`)

A knitr plot hook replaces Quarto's `<img>` with the SVG itself, inside `<div class="plot-svg">`:

- The plot text uses the slides' web font (every `font-family` becomes `Inter, sans-serif`).
- CSS can style the plots, and scripts can find text inside them (the code-to-plot links need this).
- `fig-alt` becomes `role="img" aria-label="…"`.
- Element ids get a prefix per plot, because every inline SVG on the page shares one id space.
- Devices: `svglite`, with `bg = "transparent"` and `fix_text_size = FALSE`.
- The hook wraps its output in `::: {.cell-output-display}` itself, as Quarto's own
  hook would. The scripts look for that class.

### 3.3 Plots that build with the code: `plot_steps()`

Two chunks: the code you show, and a chunk that draws it step by step.

````markdown
::: build
::: build-code
```{r}
#| label: ggplot-demo
#| echo: true
#| eval: false
#| code-line-numbers: "1-5|7|7-9|7-12|7-15|"
...code...
```
:::
::: build-plot
```{r}
#| results: asis
#| fig-width: 8.6
#| fig-height: 7.6
#| fig-alt: "Alt text of the finished plot"
plot_steps("ggplot-demo", from = 7, add = theme_minimal(base_size = 18))
```
:::
:::
````

- It reads the labelled chunk's code and its `code-line-numbers`
  (`knitr::knit_code$get(label)` and its `"chunk_opts"` attribute).
- For each step, it runs the code up to the step's last highlighted line, once, in
  the knit environment. When a step ends inside an expression, it drops the trailing
  `+` or `|>` and shows the partial plot.
- `from`: steps before this line get no plot. `add`: added to every plot (slide-size
  themes, kept out of the code on the slide). `last`: a function applied to the last
  plot (for example, adding a close-up inset). `raster = TRUE`: PNG at 200 dpi, for
  plots with too many shapes for SVG.
- Steps that fail to draw are skipped. The last plot gets `fig-alt`; the others get
  a generic label.
- Output: `<div class="plot-stack">` holding `<div class="plot-step" data-step="k">`.
  The CSS stacks them in one grid cell; the script shows the one for the current step.
- If a later chunk needs objects from the shown code, run that chunk (`output: false`)
  instead of `eval: false`.

`plots_at_steps(list_of_plots_or_html, steps, alts, class = "step-row")` is the
general version: any plots or HTML, each shown at a given step. `demo_table()`
draws small tables with key, matched and missing cells marked.

### 3.4 Explanation boxes tied to code steps (`after-body.html`)

```markdown
::: {.anno data-cell="1" data-step="3" data-lines="2"}
**Put the sf object first** in the join, so the result is still sf.
:::
```

- The box explains line 2 of the slide's first code cell, and appears at step 3 of
  its `code-line-numbers` sequence. Step 1 is the slide's start.
- `data-output="1"`: the box explains the printed output of cell 1, and appears with it.
- The script draws a bracket on the lines and a connector to the box. Positions come
  from the rendered text, so they follow the font.
- Slide class `.output-before-all`: each cell's output appears before its last step.

### 3.5 Links from code arguments to the plot

Put this after the `build` block, on a slide with `plot_steps()`:

```html
<script type="application/json" class="plot-links">
[ {"step": 2, "line": 7, "code": "x = men", "to": "men"},
  {"step": 3, "line": 9, "code": "colour = \"#be830e\"", "to": "point", "edge": "above", "lane": 1} ]
</script>
```

- `to`: a text in that step's plot, or `"point"` for the leftmost point.
- `edge` and `lane` are optional, and adjust the route of the connector.
- This only works with SVG plots, because the script finds the text inside them.

### 3.6 Built-in Quarto features used

- `#| output-location: fragment`: code first, then its output as a fragment
  (it renders as two `.cell` divs with the same code).
- Fragments on any div or span: `::: {.fragment .result-card}`, `[Today's focus]{.fragment .tag}`.
- Hidden setup chunks (no output) placed just before the slide that needs them.
- `#| results: asis` for chunks that write their own HTML. They emit
  ```` ```{=html} ```` fences so pandoc leaves the HTML alone.
- Raw HTML or SVG blocks (a route map, a file-format map) inside
  ```` ```{=html} ```` fences, styled from `styles.css`.

### 3.7 Slide design patterns (classes in `styles.css`)

Reusable layout classes. Copy `styles.css`, then rename or retune.

- Statement and part slides: `## Part 1 {.statement-slide .part-slide}` with
  `.part-layout`, `.part-message`, `.part-sub` and `.part-image`.
- Code beside a plot: `.build`, `.build-code` and `.build-plot`.
- Text labels: `.eyebrow` (small caps label), `.insight` (callout),
  `.code-note`, `.slide-note`, `.slide-footnote`, `.file-source`.
- Cards and grids: `.pkg-grid` and `.pkg-card`, `.space-grid`, `.vt-grid`,
  `.step-row` (3 across) and `.layout-row` (4 across).
- Closing slide: `.closing-slide`, with `.summary-layout`, a QR code and links.
- Colours: ink `#203c34`, cream `#f8f6ef`, gold `#be830e`, sage `#8fb3a0`.
  The ggplot theme uses the same values (`theme_void` plus `ink` text).

## 4. Gotchas met along the way

- **Quarto versions differ.** The live deck was built with Quarto 1.9.12; this machine
  has 1.11.9 (bundled with Positron). 1.11 adds `aria-label`s to code-line anchors,
  and treats wrapper divs differently.
- **Free-text `date:` shows "Invalid Date" in 1.11.** Use a real date, with
  `date-format` and the free text in `[ ]`.
- **A markdown image alone in a paragraph becomes a captioned figure.** Write
  `![](src){.class fig-alt="…"}` instead.
- **Raw `<img src>` versus markdown images.** In the rendered HTML, a markdown image
  appears as `<img data-src>` (lazy loading); raw HTML in the source keeps `src`.
- **`code-copy: false`** turns off the copy buttons, which the live deck doesn't have.
- **Chunk-hook output adds a `.cell` wrapper**, so don't wrap `results: asis` output yourself.
- **Rendering outside the project** (for example a test `.qmd` in /tmp) can't find the
  renv packages. Run it with `R_LIBS=<project>/renv/library/...`.
- **`quarto-journals/springer-nature` no longer exists.** `template.qmd` came from
  `emitanaka/quarto-springer-nature`.

## 5. Rebuilding any rendered Quarto deck (`tools/`)

The pipeline, for when you only have a deck's rendered HTML:

1. **Download** the page: `curl -sSL -o live.html <url>`. Look at the
   `<link>`/`<script src>` tags, `data-background-image`s, `<img>`s and CSS `url()`s,
   and download each asset.
2. **Strip** base64 data URIs, to get a readable copy.
3. **`tools/convert.py live.html draft.qmd chunks.json`:**
   - Each `<section>` becomes `## Title {#id .classes data-…}`.
   - Each slide body goes through `quarto pandoc -f html+raw_html -t markdown`
     (fenced divs and bracketed spans).
   - SVG, canvas, script and raw-`src` images are kept as raw HTML.
   - Each code cell becomes an R chunk, plus a record of its options in `chunks.json`.
   - The code comes from the rendered `<pre><code>` when it is shown, or from the cell's
     `data-original.code` attribute when hidden (a list of lines with unescaped quotes,
     split carefully). Check every decoded line against the deck's R script.
4. **`tools/finalize.py draft.qmd chunks.json header.qmd index.qmd`:** sets chunk options
   from what the HTML shows:
   - `echo` and `code-line-numbers`.
   - `fig-width` and `fig-height` from the SVG `width`/`height` in pt ÷ 72.
   - `fig-alt` from `aria-label`.
   - `output-location: fragment` for code and output pairs.
   - Labels for `plot_steps()` targets, and the hidden setup chunks.

   The chunk numbers in it are specific to this deck, so edit the sets at its top
   for another one.
5. **`tools/compare.py local.html live.html`:** compares each slide's class,
   attributes, fragments, plot steps, SVG and PNG counts, wrappers and alt text.
   Iterate until only harmless differences remain.
6. **Check visually** with headless Chrome:
   `"Google Chrome" --headless=new --user-data-dir=<tmp> --window-size=1920,1080 --virtual-time-budget=15000 --screenshot=out.png "<url>#/<slide-id>"`.
   Serve the local render with `python3 -m http.server`.

## 6. Starting a new deck from this one

1. Copy `index.qmd`, `styles.css`, `title-page.css`, `after-body.html`, `code/slide-helpers.R`,
   `fonts/` and `js/` (only the scripts you need), and run `quarto add anuopensci/quarto-anu-revealjs`.
2. Change the YAML: title, date, footer, title background. Retune the colour
   variables at the top of `styles.css`.
3. Keep the setup chunk's theme, colours and `source("code/slide-helpers.R")`. Replace
   the data and slide chunks with your own.
4. Use the patterns in section 3: `build` slides with `plot_steps()`, `.anno` boxes,
   `plot-links`, `output-location: fragment`, and statement slides between parts.
5. Remove the language toggle (`js/hindi.js`, `js/language-toggle.js` and their tags
   in `after-body.html`) unless you provide your own translations.

Credit: the design, text, data and R code of the deck are Emi Tanaka's (ANU). The
helpers in `code/slide-helpers.R` and the scripts in `tools/` were rewritten for this rebuild.
