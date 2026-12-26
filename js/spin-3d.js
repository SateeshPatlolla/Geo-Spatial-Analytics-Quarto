// A small 3D viewer for the slides, with no libraries. It turns a model about its
// upright axis while its slide is showing (spinning, or rocking from side to side), and
// lets you drag to turn it and to tilt it. Used by js/quake-3d.js and js/brain-3d.js.
//
//   Spin3D.create(canvas, {
//     radius, zmin, zmax,    // the model's reach from its axis, and its height, in its units
//     angle, tilt,           // the first view, in degrees: turned about the axis, and from above
//     tiltMin, tiltMax,      // how far up or down a drag may tilt it
//     motion,                // { spin: degrees per second } or { rock: degrees, period: seconds }
//     margin,                // CSS pixels kept clear: { left, right, top, bottom }
//     maxRatio,              // most device pixels per CSS pixel (default 3; fewer is faster)
//     render(view)           // draws one frame; see view() below
//   })
(function () {
  "use strict";
  const DEG = Math.PI / 180;
  const still = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  const revealScale = () => (window.Reveal && window.Reveal.getScale && window.Reveal.getScale()) || 1;

  function create(canvas, o) {
    const ctx = canvas.getContext("2d");
    const margin = Object.assign({ left: 4, right: 4, top: 8, bottom: 30 }, o.margin || {});
    const tiltMin = (o.tiltMin ?? 0) * DEG, tiltMax = (o.tiltMax ?? 45) * DEG;
    const motion = o.motion || {};
    let base = (o.angle ?? 0) * DEG, tilt = (o.tilt ?? 15) * DEG, clock = 0;
    let width = 0, height = 0, ratio = 1, scale = 1;
    let layer = null, layerCtx = null, image = null, depth = null;
    let running = false, last = null, drag = null;

    const angle = () => motion.rock
      ? base + motion.rock * DEG * Math.sin(2 * Math.PI * clock / motion.period)
      : base + (motion.spin || 0) * DEG * clock;
    // Height of the drawing, in model units, seen from `b` above.
    const tall = (b) => (o.zmax - o.zmin) * Math.cos(b) + 2 * o.radius * Math.sin(b);

    function resize() {
      width = canvas.clientWidth; height = canvas.clientHeight;
      if (!width || !height) return;
      ratio = Math.min(o.maxRatio || 3, (window.devicePixelRatio || 1) * revealScale());
      canvas.width = Math.round(width * ratio);
      canvas.height = Math.round(height * ratio);
      layer = document.createElement("canvas");
      layer.width = canvas.width; layer.height = canvas.height;
      layerCtx = layer.getContext("2d");
      image = layerCtx.createImageData(layer.width, layer.height);
      depth = new Float32Array(layer.width * layer.height);
      let most = 0;
      for (let b = tiltMin; b <= tiltMax + 1e-9; b += DEG) most = Math.max(most, tall(b));
      scale = Math.min((width - margin.left - margin.right) / (2 * o.radius),
                       (height - margin.top - margin.bottom) / most);   // CSS pixels per unit
      draw();
    }

    // Everything a render function needs for one frame. Screen positions are in CSS
    // pixels; `dist` grows away from the viewer.
    function view() {
      const a = angle(), b = tilt;
      const ca = Math.cos(a), sa = Math.sin(a), cb = Math.cos(b), sb = Math.sin(b);
      const cx = margin.left + (width - margin.left - margin.right) / 2;
      const cy = margin.top + (height - margin.top - margin.bottom) / 2 + (o.zmin + o.zmax) / 2 * cb * scale;
      return {
        ctx, width, height, ratio, scale, angle: a, tilt: b,
        // [screen x, screen y, dist] of a model point.
        project(x, y, z, out = [0, 0, 0]) {
          const X = x * ca - y * sa, D = x * sa + y * ca;
          out[0] = cx + X * scale; out[1] = cy - (z * cb + D * sb) * scale; out[2] = D * cb - z * sb;
          return out;
        },
        // A direction (such as a normal) in view terms: [right, up, away].
        turn(x, y, z, out = [0, 0, 0]) {
          const X = x * ca - y * sa, D = x * sa + y * ca;
          out[0] = X; out[1] = z * cb + D * sb; out[2] = D * cb - z * sb;
          return out;
        },
        // A cleared image, with a depth buffer, in device pixels; then blit() to show it.
        raster() {
          image.data.fill(0); depth.fill(Infinity);
          return { data: image.data, depth, W: layer.width, H: layer.height, k: ratio };
        },
        blit() {
          layerCtx.putImageData(image, 0, 0);
          ctx.save(); ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.drawImage(layer, 0, 0); ctx.restore();
        }
      };
    }

    function draw() {
      if (!width) return;
      ctx.setTransform(ratio, 0, 0, ratio, 0, 0);
      ctx.clearRect(0, 0, width, height);
      o.render(view());
      ctx.setTransform(ratio, 0, 0, ratio, 0, 0);
      ctx.fillStyle = "#5b6b63"; ctx.font = "500 15px Inter, sans-serif";
      ctx.textAlign = "left"; ctx.textBaseline = "alphabetic";
      ctx.fillText(window.deckText ? window.deckText("spaces", "Drag to turn") : "Drag to turn", 0, height - 8);
    }

    function frame(t) {
      if (!running) return;
      if (last !== null && !drag && !still) clock += Math.min(0.1, (t - last) / 1000);
      last = t;
      draw();
      requestAnimationFrame(frame);
    }
    const start = () => { if (!running) { running = true; last = null; requestAnimationFrame(frame); } };
    const stop = () => { running = false; };

    canvas.addEventListener("pointerdown", (e) => {
      drag = { x: e.clientX, y: e.clientY };
      try { canvas.setPointerCapture(e.pointerId); } catch (err) { /* not captured: fine */ }
      e.preventDefault(); e.stopPropagation();
    });
    canvas.addEventListener("pointermove", (e) => {
      if (!drag) return;
      const s = revealScale();
      base += (e.clientX - drag.x) / s * 0.012;
      tilt = Math.min(tiltMax, Math.max(tiltMin, tilt + (e.clientY - drag.y) / s * 0.006));
      drag = { x: e.clientX, y: e.clientY };
      if (!running) draw();
    });
    const end = () => { drag = null; last = null; };
    canvas.addEventListener("pointerup", end);
    canvas.addEventListener("pointercancel", end);
    canvas.addEventListener("touchstart", (e) => e.stopPropagation(), { passive: true });

    const R = window.Reveal;
    if (!R) { resize(); start(); }
    else {
      const slide = canvas.closest("section");
      const enter = () => { if (R.getCurrentSlide() === slide) { resize(); start(); } else stop(); };
      if (R.isReady()) { resize(); enter(); } else R.on("ready", () => { resize(); enter(); });
      R.on("slidechanged", enter);
      R.on("resize", resize);
    }
    if (document.fonts) document.fonts.ready.then(() => { if (width) draw(); });
    return {
      draw,
      set(view) {                                   // for checking a view from the console
        if (view.angle !== undefined) { base = view.angle * DEG; clock = 0; }
        if (view.tilt !== undefined) tilt = view.tilt * DEG;
        draw();
      }
    };
  }

  window.Spin3D = { create };
})();
