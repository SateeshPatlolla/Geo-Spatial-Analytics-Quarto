/* The globe on the "Maps have coordinate reference systems" slide.
 *
 * Six stages, each Earth model followed by its flat map (Equal Earth, centred on India):
 *   0 sphere      1 its map
 *   2 ellipsoid   3 its map (a dashed ghost shows the sphere's map, to show the shift)
 *   4 lumpy Earth (the geoid)   5 its map, coloured by geoid height
 * The stage is a number s from 0 to 5. Drag the handle or click a stage name to set it;
 * the slide's five fragments also step through the stages, so a clicker works too.
 *
 * Each point is drawn at a blend of its places on the globe (orthographic view of the
 * model) and on the flat map (Equal Earth for that model: on an ellipsoid it uses the
 * authalic latitude, as PROJ does). The visible part of the globe grows from a
 * hemisphere to the whole Earth as it unrolls; d3-geo clips the shapes to it. Data come
 * from code/05-crs-globe.R (js/crs-globe-data.js); longitudes there are relative to the
 * centre of the view.
 */
(function () {
  "use strict";
  const DATA = window.CRS_GLOBE_DATA;
  const d3 = window.d3 || window.d3v6;   // js/d3.v6.min.js (from r2d3) is d3v6
  if (!DATA || !d3) return;

  const deg = Math.PI / 180;
  const R = 6371007;                      // mean Earth radius (m)
  const GEOID_X = 7000;                   // geoid heights, exaggerated 7,000 times
  const FLAT = 30 / 298.257223563;        // WGS 84 flattening, exaggerated 30 times
  const GLOBE = 1.25;                     // globe a little larger than true scale
  const LAST = 5;                         // stages 0 to 5
  const SECONDS_PER_STAGE = 1.4;

  const OCEAN = [233, 238, 233], LAND = "#b9cbbf", GOLD = "#be830e", INK = "#203c34";
  const GRATICULE = [201, 211, 203, 1], GRATICULE_GEOID = [255, 255, 255, 0.5];
  // Geoid heights: blue below the ellipsoid, gold above.
  const RAMP = [[-100, [29, 90, 115]], [-50, [111, 160, 178]], [0, [238, 240, 228]],
                [50, [230, 187, 99]], [100, [169, 98, 12]]];

  // ---- Geoid height (m) at a point, bilinear on the 2-degree grid ---------------------
  const G = DATA.geoid;
  function geoid(lam, phi) {            // radians, longitude relative to the centre
    let lon = lam / deg + DATA.lon0;
    lon = ((lon + 180) % 360 + 360) % 360 - 180;
    const fx = Math.min(Math.max((lon - G.lon) / G.step, 0), G.nx - 1.000001);
    const fy = Math.min(Math.max((phi / deg - G.lat) / G.step, 0), G.ny - 1.000001);
    const i = Math.floor(fx), j = Math.floor(fy), u = fx - i, v = fy - j;
    const h = G.heights, at = (a, b) => h[b * G.nx + a];
    return (1 - u) * (1 - v) * at(i, j) + u * (1 - v) * at(i + 1, j) +
           (1 - u) * v * at(i, j + 1) + u * v * at(i + 1, j + 1);
  }
  function ramp(n) {
    if (n <= RAMP[0][0]) return RAMP[0][1];
    for (let k = 1; k < RAMP.length; k++) {
      if (n <= RAMP[k][0]) {
        const [n0, c0] = RAMP[k - 1], [n1, c1] = RAMP[k];
        const w = (n - n0) / (n1 - n0);
        return c0.map((c, i) => c + w * (c1[i] - c));
      }
    }
    return RAMP[RAMP.length - 1][1];
  }

  // ---- Equal Earth (Šavrič, Patterson and Jenny 2018) ---------------------------------
  const A1 = 1.340264, A2 = -0.081106, A3 = 0.000893, A4 = 0.003796, M = Math.sqrt(3) / 2;
  function equalEarth(lam, phi) {        // on the unit sphere
    const th = Math.asin(M * Math.sin(phi)), t2 = th * th, t6 = t2 * t2 * t2;
    return [2 * Math.sqrt(3) * lam * Math.cos(th) / (3 * (9 * A4 * t6 * t2 + 7 * A3 * t6 + 3 * A2 * t2 + A1)),
            th * (A1 + A2 * t2 + t6 * (A3 + A4 * t2))];
  }

  // ---- The stage s as the model and the unrolling ----------------------------------------
  //   t   0 on the globe, 1 flat
  //   e   flattening, 0 (sphere) to 1 (the exaggerated ellipsoid)
  //   g   geoid lumps and colours, 0 to 1
  //   ghost  the sphere's map, dashed, around stage 3
  const ease = (x) => (x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2);
  const clamp01 = (x) => Math.min(1, Math.max(0, x));
  const phase = (u, a, b) => ease(clamp01((u - a) / (b - a)));
  let state;
  function setStage(s) {
    s = Math.min(LAST, Math.max(0, s));
    const k = Math.min(LAST - 1, Math.floor(s)), u = s - k;
    let t, e, g;
    switch (k) {
      case 0: t = phase(u, 0, 1); e = 0; g = 0; break;                          // sphere -> map
      case 1: t = 1 - phase(u, 0, 0.6); e = phase(u, 0.4, 1); g = 0; break;     // -> ellipsoid
      case 2: t = phase(u, 0, 1); e = 1; g = 0; break;                          // ellipsoid -> map
      case 3: t = 1 - phase(u, 0, 0.6); e = 1; g = phase(u, 0.4, 1); break;     // -> lumpy
      default: t = phase(u, 0, 1); e = 1; g = 1;                                // lumpy -> map
    }
    // Ellipsoid constants for this flattening (a = 1)
    const f = FLAT * e, e2 = f * (2 - f), ecc = Math.sqrt(e2);
    const q = (sp) => (ecc < 1e-6 ? 2 * sp
      : (1 - e2) * (sp / (1 - e2 * sp * sp) - Math.log((1 - ecc * sp) / (1 + ecc * sp)) / (2 * ecc)));
    const qp = q(1);
    state = { t, e, g, e2, q, qp, rq: Math.sqrt(qp / 2),
              ghost: clamp01(1 - Math.abs(s - 3) / 0.5) };
  }
  setStage(0);

  // The point on the model, in globe units: x right, y up, z towards the viewer.
  function onGlobe(lam, phi) {
    const { e2, g } = state;
    const sp = Math.sin(phi), cp = Math.cos(phi);
    const N = 1 / Math.sqrt(1 - e2 * sp * sp);          // geodetic latitude on the ellipsoid
    const d = g > 0 ? g * GEOID_X * geoid(lam, phi) / R : 0;   // geoid, along the normal
    return [(N + d) * cp * Math.sin(lam), (N * (1 - e2) + d) * sp, (N + d) * cp * Math.cos(lam)];
  }
  // The point on the flat map: Equal Earth with the authalic latitude on the ellipsoid.
  function onMap(lam, phi) {
    const { q, qp, rq } = state;
    const beta = Math.asin(Math.max(-1, Math.min(1, q(Math.sin(phi)) / qp)));
    const p = equalEarth(lam, beta);
    return [rq * p[0], rq * p[1]];
  }
  function raw(lam, phi) {
    const t = state.t;
    let x = 0, y = 0;
    if (t < 1) { const p = onGlobe(lam, phi); x = (1 - t) * GLOBE * p[0]; y = (1 - t) * GLOBE * p[1]; }
    if (t > 0) { const p = onMap(lam, phi); x += t * p[0]; y += t * p[1]; }
    return [x, y];
  }
  const projection = d3.geoProjection(raw).precision(0.4);
  const ghostProjection = d3.geoProjection(equalEarth).precision(0.4).clipAngle(179.9);

  // The edge of the visible part: points within angle c of the centre, traced around
  // the small circle, and along the cut opposite the centre where it is inside.
  function capOutline(c) {
    const pts = [];
    const push = (l, p) => pts.push([l * deg, p * deg]);
    if (c >= 179.9) {
      for (let p = -90; p <= 90; p += 1) push(180, p);
      for (let l = 180; l >= -180; l -= 2) push(l, 90);
      for (let p = 90; p >= -90; p -= 1) push(-180, p);
      for (let l = -180; l <= 180; l += 2) push(l, -90);
      return pts;
    }
    const cc = Math.cos(c * deg), sc = Math.sin(c * deg), cut = 180 - c;
    const circle = (th) => {
      const Y = sc * Math.cos(th * deg), Z = sc * Math.sin(th * deg);
      push(Math.atan2(Y, cc) / deg, Math.asin(Math.max(-1, Math.min(1, Z))) / deg);
    };
    for (let th = -89.5; th <= 89.5; th += 0.5) circle(th);
    for (let p = cut; p <= 90; p += 1) push(180, p);
    for (let l = 180; l >= -180; l -= 2) push(l, 90);
    for (let p = 90; p >= cut; p -= 1) push(-180, p);
    for (let th = 90.5; th <= 269.5; th += 0.5) circle(th);
    for (let p = -cut; p >= -90; p -= 1) push(-180, p);
    for (let l = -180; l <= 180; l += 2) push(l, -90);
    for (let p = -90; p <= -cut; p += 1) push(180, p);
    return pts;
  }

  // ---- Shapes ---------------------------------------------------------------------------
  // d3 wants polygon rings clockwise; reverse any polygon that comes out inside-out.
  function multipolygon(polys) {
    const coords = polys.map((rings) => {
      const p = { type: "Polygon", coordinates: rings };
      return d3.geoArea(p) > 2 * Math.PI ? rings.map((r) => r.slice().reverse()) : rings;
    });
    return { type: "MultiPolygon", coordinates: coords };
  }
  const land = multipolygon(DATA.land);
  const india = multipolygon(DATA.india);
  const graticule = { type: "MultiLineString", coordinates: [] };
  for (let m = -180; m < 180; m += 30) {
    const r = ((m - DATA.lon0 + 180) % 360 + 360) % 360 - 180;
    if (Math.abs(Math.abs(r) - 180) < 1e-6) continue;
    const line = [];
    for (let p = -90; p <= 90; p += 2) line.push([r, p]);
    graticule.coordinates.push(line);
  }
  for (const p of [-60, -30, 0, 30, 60]) {
    const line = [];
    for (let l = -180; l <= 180; l += 2) line.push([Math.max(-179.999, Math.min(179.999, l)), p]);
    graticule.coordinates.push(line);
  }

  // The whole Earth as small cells, coloured by geoid height (farthest cells first).
  const STEP = 2, NX = 360 / STEP + 1, NY = 180 / STEP + 1;
  const nodes = [];
  for (let j = 0; j < NY; j++) for (let i = 0; i < NX; i++) {
    const lam = (-180 + i * STEP) * deg, phi = (-90 + j * STEP) * deg;
    nodes.push({ lam, phi, depth: Math.cos(phi) * Math.cos(lam) });
  }
  const cells = [];
  for (let j = 0; j < NY - 1; j++) for (let i = 0; i < NX - 1; i++) {
    const lam = (-180 + (i + 0.5) * STEP) * deg, phi = (-90 + (j + 0.5) * STEP) * deg;
    cells.push({ corners: [j * NX + i, j * NX + i + 1, (j + 1) * NX + i + 1, (j + 1) * NX + i],
                 colour: ramp(geoid(lam, phi)), depth: Math.cos(phi) * Math.cos(lam) });
  }
  cells.sort((a, b) => a.depth - b.depth);
  const LIGHT = (() => { const v = [-0.45, 0.55, 0.7], n = Math.hypot(...v); return v.map((x) => x / n); })();

  // ---- Drawing --------------------------------------------------------------------------
  let root, canvas, ctx, legend, handle, fill, stops, captions, track;
  // The geoid cells are drawn small, then scaled up smoothly, so they blend into a field.
  const CELL_RES = 0.35;
  const cellCanvas = document.createElement("canvas"), cellCtx = cellCanvas.getContext("2d");
  let stage = 0, width = 0, height = 0, scale = 1;
  const mix = (a, b, w) => a.map((x, i) => x + w * (b[i] - x));
  const rgb = (c) => `rgb(${c[0] | 0},${c[1] | 0},${c[2] | 0})`;
  const rgba = (c) => `rgba(${c[0] | 0},${c[1] | 0},${c[2] | 0},${c[3].toFixed(3)})`;

  function resize() {
    if (!canvas) return;
    width = canvas.clientWidth; height = canvas.clientHeight;
    if (!width || !height) return;
    const revealScale = (window.Reveal && window.Reveal.getScale && window.Reveal.getScale()) || 1;
    const ratio = Math.min(3, (window.devicePixelRatio || 1) * revealScale);
    canvas.width = Math.round(width * ratio);
    canvas.height = Math.round(height * ratio);
    ctx.setTransform(ratio, 0, 0, ratio, 0, 0);
    cellCanvas.width = Math.ceil(width * CELL_RES);
    cellCanvas.height = Math.ceil(height * CELL_RES);
    cellCtx.setTransform(CELL_RES, 0, 0, CELL_RES, 0, 0);
    scale = Math.min(width / 5.62, height / 2.92);
    projection.scale(scale).translate([width / 2, height / 2]);
    ghostProjection.scale(scale).translate([width / 2, height / 2]);
    draw();
  }

  function draw() {
    if (!ctx || !width) return;
    setStage(stage);
    const { g, t } = state;
    const c = Math.min(179.9, 90 + 90 * t);
    projection.clipAngle(c);                   // also clears d3's cache of the old shape
    const path = d3.geoPath(projection, ctx);
    const toScreen = (q) => [width / 2 + scale * q[0], height / 2 - scale * q[1]];

    ctx.clearRect(0, 0, width, height);
    ctx.lineJoin = "round";

    // The Earth's outline, filled as ocean
    const edge = new Path2D();
    capOutline(c).forEach((p, k) => {
      const q = toScreen(raw(p[0], p[1]));
      k ? edge.lineTo(q[0], q[1]) : edge.moveTo(q[0], q[1]);
    });
    edge.closePath();
    ctx.fillStyle = rgb(OCEAN);
    ctx.fill(edge);

    // Geoid heights, shaded on the globe so the lumps show
    if (g > 0.002) {
      const cosC = Math.cos(c * deg) - 1e-9;
      const inside = nodes.map((n) => c >= 179.9 || n.depth >= cosC);
      const globe = t < 1 ? nodes.map((n) => onGlobe(n.lam, n.phi)) : null;
      const screen = nodes.map((n, k) => {
        let x = 0, y = 0;
        if (t < 1) { x = (1 - t) * GLOBE * globe[k][0]; y = (1 - t) * GLOBE * globe[k][1]; }
        if (t > 0) { const p = onMap(n.lam, n.phi); x += t * p[0]; y += t * p[1]; }
        return toScreen([x, y]);
      });
      const shading = g * (1 - t);
      cellCtx.clearRect(0, 0, width, height);
      cellCtx.lineWidth = 1 / CELL_RES;
      cellCtx.lineJoin = "round";
      for (const cell of cells) {
        const [a, b, cc, d] = cell.corners;
        if (!(inside[a] || inside[b] || inside[cc] || inside[d])) continue;
        let shade = 1;
        if (shading > 0.002) {
          const u = globe[cc].map((x, i) => x - globe[a][i]), v = globe[d].map((x, i) => x - globe[b][i]);
          let n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]];
          const len = Math.hypot(...n) || 1;
          n = n.map((x) => x / len);
          if (n[2] < 0) n = n.map((x) => -x);
          const lambert = Math.max(0, n[0] * LIGHT[0] + n[1] * LIGHT[1] + n[2] * LIGHT[2]);
          shade = 1 - shading * (1 - (0.6 + 0.5 * lambert));
        }
        const col = rgb(mix(OCEAN, cell.colour, g).map((x) => Math.min(255, x * shade)));
        cellCtx.beginPath();
        cellCtx.moveTo(...screen[a]); cellCtx.lineTo(...screen[b]);
        cellCtx.lineTo(...screen[cc]); cellCtx.lineTo(...screen[d]);
        cellCtx.closePath();
        cellCtx.fillStyle = col; cellCtx.strokeStyle = col;
        cellCtx.fill(); cellCtx.stroke();
      }
      ctx.save();
      ctx.clip(edge);
      ctx.imageSmoothingEnabled = true;
      ctx.imageSmoothingQuality = "high";
      ctx.drawImage(cellCanvas, 0, 0, width, height);
      ctx.restore();
    }

    // Graticule
    ctx.beginPath(); path(graticule);
    ctx.strokeStyle = rgba(mix(GRATICULE, GRATICULE_GEOID, g));
    ctx.lineWidth = 1; ctx.stroke();

    // Land: filled until the geoid shows, then outlined
    ctx.beginPath(); path(land);
    if (g < 0.998) { ctx.globalAlpha = 1 - g; ctx.fillStyle = LAND; ctx.fill(); }
    if (g > 0.002) { ctx.globalAlpha = 0.75 * g; ctx.strokeStyle = INK; ctx.lineWidth = 1.1; ctx.stroke(); }
    ctx.globalAlpha = 1;
    ctx.beginPath(); path(india);
    ctx.fillStyle = GOLD; ctx.fill();

    // The sphere's map, dashed, to compare with the ellipsoid's
    if (state.ghost > 0.002) {
      const ghost = d3.geoPath(ghostProjection, ctx);
      ctx.save();
      ctx.globalAlpha = state.ghost;
      ctx.setLineDash([5, 4]);
      ctx.strokeStyle = INK; ctx.lineWidth = 1.1;
      ctx.beginPath(); ghost(land); ghost(india); ctx.stroke();
      ctx.beginPath();
      capOutline(180).forEach((p, k) => {
        const q = toScreen(equalEarth(p[0], p[1]));
        k ? ctx.lineTo(q[0], q[1]) : ctx.moveTo(q[0], q[1]);
      });
      ctx.closePath(); ctx.stroke();
      ctx.restore();
    }

    // The edge
    ctx.strokeStyle = INK; ctx.lineWidth = 1.8; ctx.stroke(edge);

    // Controls
    const pc = (stage / LAST) * 100;
    handle.style.left = pc + "%";
    fill.style.width = pc + "%";
    const near = Math.round(stage);
    handle.setAttribute("aria-valuenow", stage.toFixed(2));
    handle.setAttribute("aria-valuetext", stops[near].dataset.name);
    stops.forEach((b, k) => b.classList.toggle("active", k === near));
    captions.forEach((p, k) => p.classList.toggle("active", k === near));
    legend.style.opacity = g.toFixed(3);
  }

  // ---- Moving between stages ------------------------------------------------------------
  let anim = null, syncing = false;
  function jump(s) {
    if (anim) cancelAnimationFrame(anim), (anim = null);
    stage = Math.min(LAST, Math.max(0, s));
    draw();
  }
  function animateTo(target) {
    if (anim) cancelAnimationFrame(anim);
    const from = stage, dist = Math.abs(target - from);
    if (dist < 1e-3) return jump(target);
    const ms = 1000 * SECONDS_PER_STAGE * dist, t0 = performance.now();
    const tick = (now) => {
      const w = Math.min(1, (now - t0) / ms);
      stage = from + (target - from) * w;
      draw();
      anim = w < 1 ? requestAnimationFrame(tick) : null;
    };
    anim = requestAnimationFrame(tick);
  }
  // Keep the slide's fragments in step, so the next click continues from here.
  function syncFragments(done) {
    const R = window.Reveal, slide = document.getElementById("crs-why");
    if (!R || !slide || R.getCurrentSlide() !== slide) return;
    syncing = true;
    R.navigateFragment(done - 1);
    syncing = false;
  }
  const stepsShown = () =>
    document.querySelectorAll("#crs-why .globe-step.visible").length;

  function bindControls() {
    const stageAt = (clientX) => {
      const r = track.getBoundingClientRect();
      return LAST * clamp01((clientX - r.left) / r.width);
    };
    let dragging = false;
    track.addEventListener("pointerdown", (ev) => {
      if (ev.target.closest(".globe-stop")) return;
      dragging = true;
      try { track.setPointerCapture(ev.pointerId); } catch (err) { /* not a live pointer */ }
      track.classList.add("dragging");
      jump(stageAt(ev.clientX));
      ev.preventDefault();
    });
    track.addEventListener("pointermove", (ev) => { if (dragging) jump(stageAt(ev.clientX)); });
    const end = (ev) => {
      if (!dragging) return;
      dragging = false;
      track.classList.remove("dragging");
      if (track.hasPointerCapture(ev.pointerId)) track.releasePointerCapture(ev.pointerId);
      syncFragments(Math.floor(stage + 1e-6));
    };
    track.addEventListener("pointerup", end);
    track.addEventListener("pointercancel", end);
    stops.forEach((b) => b.addEventListener("click", () => {
      const k = Number(b.dataset.stage);
      animateTo(k);
      syncFragments(k);
      b.blur();
    }));
  }

  function hook() {
    root = document.getElementById("crs-globe");
    if (!root) return;
    canvas = root.querySelector("canvas");
    ctx = canvas.getContext("2d");
    legend = root.querySelector(".globe-legend");
    track = root.querySelector(".globe-track");
    handle = root.querySelector(".globe-handle");
    fill = root.querySelector(".globe-rail-fill");
    stops = Array.from(root.querySelectorAll(".globe-stop"));
    captions = Array.from(root.querySelectorAll(".globe-caption"));
    bindControls();

    const R = window.Reveal;
    const here = () => R.getCurrentSlide() && R.getCurrentSlide().id === "crs-why";
    const onFragment = (ev) => {
      const frags = ev.fragments || [ev.fragment];
      if (syncing || !frags.some((f) => f && f.classList.contains("globe-step"))) return;
      animateTo(stepsShown());
    };
    const enter = () => { resize(); if (here()) jump(stepsShown()); };
    if (R.isReady()) enter(); else R.on("ready", enter);
    R.on("slidechanged", enter);
    R.on("resize", resize);
    R.on("fragmentshown", onFragment);
    R.on("fragmenthidden", onFragment);
    if (document.fonts) document.fonts.ready.then(resize);
  }
  window.crsGlobe = { jump, animateTo };   // for checking a stage from the console
  if (document.readyState === "complete") hook(); else window.addEventListener("load", hook);
})();
