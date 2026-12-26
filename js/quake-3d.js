// Earthquakes under India in 3D, on the "Spatial coordinates and dimension" slide (#spaces): each
// quake hangs below the map at its depth. The view rocks from side to side; drag to turn
// or tilt it. Data: window.QUAKES_3D (js/india-quakes-3d-data.js); viewer: js/spin-3d.js.
(function () {
  "use strict";
  const K = 5;                         // depth drawn 5 times deeper, to show beside 3,000 km of India
  const INK = "#203c34", SOFT = "#5b6b63", EDGE = "#b9b19a", CREAM = "#f8f6ef";

  function hook() {
    const canvas = document.getElementById("quake-3d");
    const Q = window.QUAKES_3D;
    if (!canvas || !Q || !window.Spin3D) return;
    const n = Q.x.length;
    const floor = -K * Q.bottom;
    const [x0, y0, x1, y1] = Q.box;
    const corners = [[x0, y0], [x1, y0], [x1, y1], [x0, y1]];
    const radius = Math.max(...corners.map(([x, y]) => Math.hypot(x, y)));
    const sx = new Float32Array(n), sy = new Float32Array(n), dist = new Float32Array(n);
    const order = new Uint32Array(n);
    const p = [0, 0, 0], q = [0, 0, 0];

    let ground = null, groundCtx = null;           // the map, drawn whole, then faded at once

    function shape(v, rings, ctx = v.ctx) {        // rings on the ground, as one path
      ctx.beginPath();
      for (const ring of rings) {
        for (let i = 0; i < ring.length; i += 2) {
          v.project(ring[i], ring[i + 1], 0, p);
          if (i === 0) ctx.moveTo(p[0], p[1]); else ctx.lineTo(p[0], p[1]);
        }
        ctx.closePath();
      }
    }

    function render(v) {
      const ctx = v.ctx;
      const top = corners.map(([x, y]) => v.project(x, y, 0, []));
      const bottom = corners.map(([x, y]) => v.project(x, y, floor, []));

      // The box's floor and upright edges.
      ctx.lineWidth = 1; ctx.strokeStyle = EDGE;
      ctx.beginPath();
      for (let i = 0; i < 4; i++) {
        const j = (i + 1) % 4;
        ctx.moveTo(bottom[i][0], bottom[i][1]); ctx.lineTo(bottom[j][0], bottom[j][1]);
        ctx.moveTo(top[i][0], top[i][1]); ctx.lineTo(bottom[i][0], bottom[i][1]);
      }
      ctx.stroke();

      // The quakes, farthest first, with a faint line up to the ground from the deep ones.
      for (let i = 0; i < n; i++) {
        v.project(Q.x[i], Q.y[i], -K * Q.depth[i], p);
        sx[i] = p[0]; sy[i] = p[1]; dist[i] = p[2]; order[i] = i;
      }
      order.sort((a, b) => dist[b] - dist[a]);
      ctx.lineWidth = 0.6; ctx.globalAlpha = 0.35;
      for (const i of order) {
        if (Q.depth[i] <= 70) continue;
        v.project(Q.x[i], Q.y[i], 0, q);
        ctx.strokeStyle = Q.colour[i];
        ctx.beginPath(); ctx.moveTo(q[0], q[1]); ctx.lineTo(sx[i], sy[i]); ctx.stroke();
      }
      ctx.globalAlpha = 0.85;
      for (const i of order) {
        ctx.fillStyle = Q.colour[i];
        ctx.beginPath(); ctx.arc(sx[i], sy[i], Q.r[i], 0, 2 * Math.PI); ctx.fill();
      }

      // The ground, with the land and India, over the quakes like a veil: we look down
      // through it, so quakes under the map look fainter than those below its edge.
      const W = Math.round(v.width * v.ratio), H = Math.round(v.height * v.ratio);
      if (!ground || ground.width !== W || ground.height !== H) {
        ground = document.createElement("canvas");
        ground.width = W; ground.height = H;
        groundCtx = ground.getContext("2d");
      }
      const g = groundCtx;
      g.setTransform(1, 0, 0, 1, 0, 0); g.clearRect(0, 0, W, H);
      g.setTransform(v.ratio, 0, 0, v.ratio, 0, 0);
      g.beginPath();
      top.forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y)));
      g.closePath();
      g.fillStyle = "#f1efe6"; g.fill();
      shape(v, Q.land, g); g.fillStyle = "#dfe6dc"; g.fill("evenodd");
      shape(v, Q.india, g); g.fillStyle = "#cfdccf"; g.fill("evenodd");
      ctx.globalAlpha = 0.5;
      ctx.save(); ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.drawImage(ground, 0, 0); ctx.restore();
      ctx.globalAlpha = 1;
      shape(v, Q.india);
      ctx.strokeStyle = INK; ctx.lineWidth = 0.6; ctx.stroke();
      ctx.beginPath();
      top.forEach(([x, y], i) => (i ? ctx.lineTo(x, y) : ctx.moveTo(x, y)));
      ctx.closePath();
      ctx.strokeStyle = EDGE; ctx.lineWidth = 1; ctx.stroke();

      // Depth marks on the front upright edge farther to the left.
      const near = [0, 1, 2, 3].sort((i, j) => top[i][2] - top[j][2]).slice(0, 2);
      const left = top[near[0]][0] < top[near[1]][0] ? near[0] : near[1];
      const [cx, cy] = corners[left];
      ctx.font = "500 14px Inter, sans-serif"; ctx.fillStyle = SOFT;
      ctx.textAlign = "right"; ctx.textBaseline = "middle";
      for (let d = 0; d <= Q.bottom; d += 100) {
        v.project(cx, cy, -K * d, p);
        ctx.fillText(d + " km", p[0] - 6, p[1]);
      }

      // Names of the deep clusters, beside them.
      ctx.font = "500 14px Inter, sans-serif"; ctx.textAlign = "left";
      ctx.lineJoin = "round"; ctx.lineWidth = 3; ctx.strokeStyle = CREAM; ctx.fillStyle = INK;
      for (const l of Q.labels) {
        v.project(l.x, l.y, -K * l.depth, p);
        const text = window.deckText ? window.deckText("spaces", l.text) : l.text;   // English or Hindi
        ctx.strokeText(text, p[0] + 7, p[1]); ctx.fillText(text, p[0] + 7, p[1]);
      }
    }

    window.quake3d = window.Spin3D.create(canvas, {
      radius, zmin: floor, zmax: 0,
      angle: -18, tilt: 18, tiltMin: 5, tiltMax: 75,
      motion: { rock: 30, period: 14 },
      margin: { left: 56, right: 4, top: 8, bottom: 30 },
      render
    });
  }
  if (document.readyState === "complete") hook(); else window.addEventListener("load", hook);
})();
