# Data for the slides

All data are open and from India, except the earthquake catalogue (USGS), the
land and rivers (Natural Earth), and the Australian election data. The small maps on the boundaries slide are drawn
by `code/02-boundary-examples.R`. The Australian election data ship with hexmap
(`aus_election_2025`), so they have no file here; `code/03-take-home.R` draws the
hex map animation on the take-home slide from them, and `code/04-take-home-ggincerta.R`
draws its ggincerta animation from the census files here. The globe on the coordinate
reference systems slide, and the 3D earthquakes and brain on the "Spatial coordinates and dimension" slide,
are described below. The flat brain on that slide is the Desikan–Killiany
atlas that ships with the ggseg R package (Mowinckel and Vidal-Piñeiro, 2020), so it has no file here. `code/01-data.R` prepares the files here from the
downloads in `raw/`; run it from the talk folder with `Rscript code/01-data.R`.
Every boundary file is simplified to a tolerance of 1 km, in an Albers equal-area
projection for India, and stored in longitude and latitude (WGS 84).

| File | Contents | Source | Licence |
|:--|:--|:--|:--|
| `india-outline.gpkg` | India's outline | Survey of India, via DataMeet maps: [`Country/india-soi.geojson`](https://github.com/datameet/maps/blob/master/Country/india-soi.geojson) | CC BY-SA 2.5 India |
| `india-districts.gpkg` | 640 Census 2011 districts: census code and the map's name | Census 2011 district map digitised by DataMeet: [`Survey-of-India-Index-Maps/Boundaries/India-Districts-2011Census.shp`](https://github.com/datameet/maps/tree/master/Survey-of-India-Index-Maps/Boundaries) | CC BY-SA 2.5 India |
| `census-2011-districts.csv` | Population, children aged 0–6 by sex, and literates and population aged 7+ by sex, for each district | Census of India 2011, Primary Census Abstract, via indiaset/census-2011 on Hugging Face: [`census_2011_districts_final.parquet`](https://huggingface.co/datasets/indiaset/census-2011/blob/main/census_2011_districts_final.parquet) | CC BY 4.0 (dataset); Census of India |
| `lok-sabha-2024.gpkg` | 543 Lok Sabha constituencies, with zone, state, the winner's party and its alliance | Boundaries: Shijith P. K.'s 2024 map ([2024_maps_supplement](https://github.com/shijithpk/2024_maps_supplement)), via India Geodata: [`india-pc-2024.geojson`](https://github.com/yashveeeeeeer/india-geodata/releases/tag/electoral-boundaries-2026-11) in release `electoral-boundaries-2026-11`. Winners: Election Commission of India (below), via India Geodata: [`eci-lok-sabha-2024-winners-542.csv`](https://github.com/yashveeeeeeer/india-geodata/releases/tag/electoral-results-eci-2026-11-28) | Boundaries: DataMeet CC BY-SA 2.5 India base, with Unlicense supplements. Results: GODL-India |
| `lok-sabha-2019.gpkg` | The 543 Lok Sabha constituencies of the 2008 delimitation (the 2009–2019 elections): `pc_id` (state code × 100 + seat number), state and name | DataMeet maps: [`parliamentary-constituencies/india_pc_2019_simplified.geojson`](https://github.com/datameet/maps/tree/master/parliamentary-constituencies), simplified by Arun Ganesh; names from India Policy Insights (DataMeet's table names seat 2730 wrongly), Ladakh as its own union territory, Orissa as Odisha | CC0 1.0 |
| `women-internet.csv` | Women aged 15–49 who have ever used the internet (%), with the 95% credible interval, for each constituency above; one seat, Baharampur, has no estimate | India Policy Insights (Harvard Geographic Insights Lab), indicator 102 "Internet Usage [Women]" in `IPI_PC_Data.xlsx` from the [IPI open dataset](https://doi.org/10.7910/DVN/7QB1BY): model-based estimates from NFHS-5 (2019–21). Rajpal et al. (2025), *Scientific Data* 12:1592, [doi:10.1038/s41597-025-05923-8](https://doi.org/10.1038/s41597-025-05923-8) | CC0 1.0 |
| `india-states.gpkg` | 36 states and union territories, with their zone | Dissolved from the constituency map above, including its areas that are not seats | As above |
| `india-rivers.gpkg` | Major rivers (Natural Earth scale rank 7 or less), clipped to India | Natural Earth: [1:10m rivers and lake centrelines](https://www.naturalearthdata.com/downloads/10m-physical-vectors/10m-rivers-lake-centerlines/) | Public domain |
| `asia-land.gpkg` | Land around India, with coastlines but no borders | Natural Earth: [1:50m land](https://www.naturalearthdata.com/downloads/50m-physical-vectors/50m-land/) | Public domain |
| `maize-point-cloud.csv` | A laser-scanned maize plant: 20,000 of the 1.4 million points of plant M01 on 25 March, without the soil, with x, y and z in mm and the organ (stem, leaves 1–4); made by `code/06-maize-point-cloud.R`, which also writes the same points to `js/maize-point-cloud-data.js` for `js/plant-spin.js`. Not on the slides at present: the 3D brain took the plant's place | Pheno4D (Schunck et al., 2021, *PLOS ONE* 16(8): e0256340, [doi:10.1371/journal.pone.0256340](https://doi.org/10.1371/journal.pone.0256340)), via the Hugging Face copy [`Project-AgML/pheno4d_point_cloud_segmentation`](https://huggingface.co/datasets/Project-AgML/pheno4d_point_cloud_segmentation), file `raw/train-00000-of-00016.parquet`, in `raw/pheno4d/`, downloaded 2026-12-24 | CC BY 4.0 (as stated on the Hugging Face copy) |
| `india-quakes.csv` | 2,325 earthquakes of magnitude 5 or more, 2000–2025, latitude 4–40° N, longitude 64–100° E | USGS earthquake catalogue: [this query](https://earthquake.usgs.gov/fdsnws/event/1/query?format=csv&starttime=2000-01-01&endtime=2026-01-01&minmagnitude=5&minlatitude=4&maxlatitude=40&minlongitude=64&maxlongitude=100&orderby=time-asc) returns the 2,325 rows | Public domain |
| `karnataka-subdistricts.gpkg` | The 179 Census 2011 sub-districts (taluks) of Karnataka, for the boundaries slide | SHRUG v2.2, Open Polygons, "PC11 Subdistrict Polygons" from the [SHRUG download page](https://www.devdatalab.org/shrug_download/); Karnataka (`pc11_state_id` 29) only, made by `code/02-boundary-examples.R` | CC BY-NC-SA 4.0 (Development Data Lab; Asher, Lunt, Matsuura and Novosad, 2021) |
| `new-delhi-roads.gpkg` | Roads in central New Delhi, for the boundaries slide | OpenStreetMap, from the [Overpass API](https://overpass-api.de/api/interpreter) (query in `code/02-boundary-examples.R`), downloaded 2026-12-20 to `raw/osm/new-delhi.osm` | ODbL, © OpenStreetMap contributors |

## The globe on the coordinate reference systems slide

The globe is drawn in the browser by `js/crs-globe.js`. Its data are in
`js/crs-globe-data.js`, written by `code/05-crs-globe.R`:

| Data | Source | Licence |
|:--|:--|:--|
| Land, without Antarctica and islets under 200 km² | Natural Earth [1:50m land](https://www.naturalearthdata.com/downloads/50m-physical-vectors/50m-land/), in `raw/naturalearth/ne_50m_land.gpkg` | Public domain |
| India's outline | `india-outline.gpkg`, above | CC BY-SA 2.5 India |
| Geoid heights on a 2° grid | EGM96 (US National Geospatial-Intelligence Agency), 15′ grid from the PROJ data CDN: [`us_nga_egm96_15.tif`](https://cdn.proj.org/us_nga_egm96_15.tif), in `raw/egm96/`, downloaded 2026-12-20 | Public domain |

`js/d3.v6.min.js` is d3 version 6.2.0 (ISC licence, © Mike Bostock), copied from the
r2d3 R package, which names it `d3v6`.

## The 3D views on the "Spatial coordinates and dimension" slide

The earthquakes and the brain are drawn in the browser by `js/spin-3d.js` (a small 3D
viewer), with `js/quake-3d.js` and `js/brain-3d.js`. Their data are written by
`code/07-spatial-3d.R`:

| File | Data | Source | Licence |
|:--|:--|:--|:--|
| `js/india-quakes-3d-data.js` | The 1,787 earthquakes in a box around India, in km (Albers equal-area), with the land and India's outline | `india-quakes.csv`, `asia-land.gpkg` and `india-outline.gpkg`, above | As above |
| `js/brain-3d-data.js` | The cortex as 40,960 triangles (both hemispheres of the fsaverage5 pial surface), in mm, with each triangle's lobe | The [ggseg.meshes](https://ggsegverse.github.io/ggseg.meshes/) R package (version 0.0.1, from FreeSurfer's fsaverage5), with lobes from the Desikan–Killiany atlas in ggseg | MIT |

`code/07-spatial-3d.R` needs the ggseg3d and ggseg.meshes R packages (both on CRAN).

## Required credit for the election results

Election Commission of India, 2025, Constituency-wise Detailed Result during 2024,
Open Government Data Platform India, updated 30/01/2025,
<https://www.data.gov.in/resource/constituency-wise-detailed-result-during-2024>.
Published under Government Open Data License – India: <https://www.data.gov.in/Godl>.
CSV snapshot archived by in-rolls; the winners extract is an India Geodata derivative.

Changes: seat names were matched to the constituency map (12 spellings differ), Surat
(won unopposed, so absent from the count) was added, and parties were grouped into the
NDA and INDIA alliances as listed in `code/01-data.R`. The totals match the declared
result: NDA 293, INDIA 234, others 16.

## Cautions

- The constituency map is a community-digitised display map, not a certified survey;
  its author warns of georeferencing errors. Two of its features, the parts of
  Jammu & Kashmir and Ladakh outside any constituency, are display-only and are used
  only for the state outlines.
- The Census 2011 district map has no districts for part of Jammu & Kashmir and
  Ladakh, so every district map in the slides is drawn over India's outline.
- District names differ between the map and the census in 28 districts; the census
  codes match for all 640, and the slides join by code.
- Natural Earth and other global datasets do not draw India's borders as India's
  official maps do. They are used here only for physical features (land and rivers),
  never for borders.
