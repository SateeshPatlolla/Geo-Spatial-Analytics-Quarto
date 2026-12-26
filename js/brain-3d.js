// The brain in 3D, on the "Spatial coordinates and dimension" slide (#spaces): the cortex as a mesh
// of triangles, coloured by lobe as in the flat brain beside it, turning slowly; drag to
// turn or tilt it. The surface is shaded by how much it faces a light at the upper left,
// smoothly across each triangle, and drawn into an image with a depth buffer, so nearer
// triangles hide farther ones.
// Data: window.BRAIN_3D (js/brain-3d-data.js); viewer: js/spin-3d.js.
(function () {
  "use strict";
  const LOBE_COLOURS = {
    frontal: "#e3a92b", parietal: "#8fb3a0", temporal: "#b9cbbf",
    occipital: "#6f9583", insula: "#f1c56d", cingulate: "#efd9a7"
  };
  const NONE = "#e6e1d3";                           // the medial wall, in no region
  const LIGHT = (() => { const l = [-0.5, 0.6, -0.75], s = Math.hypot(...l); return l.map((x) => x / s); })();
  const rgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));
  const bytes = (b64) => Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));

  function hook() {
    const canvas = document.getElementById("brain-3d");
    const B = window.BRAIN_3D;
    if (!canvas || !B || !window.Spin3D) return;
    const V = Float32Array.from(new Int16Array(bytes(B.vertices).buffer), (v) => v / 10);   // mm
    const F = new Uint16Array(bytes(B.faces).buffer);
    const lobe = bytes(B.lobe);
    const nv = V.length / 3, nf = F.length / 3;
    const palette = [rgb(NONE), ...B.lobes.map((l) => rgb(LOBE_COLOURS[l]))];

    // Each triangle's outward normal, and each corner's: the sum of its triangles'
    // normals, weighted by their areas.
    const N = new Float32Array(nf * 3), VN = new Float32Array(nv * 3);
    for (let f = 0; f < nf; f++) {
      const a = 3 * F[3 * f], b = 3 * F[3 * f + 1], c = 3 * F[3 * f + 2];
      const ux = V[b] - V[a], uy = V[b + 1] - V[a + 1], uz = V[b + 2] - V[a + 2];
      const wx = V[c] - V[a], wy = V[c + 1] - V[a + 1], wz = V[c + 2] - V[a + 2];
      const nx = uy * wz - uz * wy, ny = uz * wx - ux * wz, nz = ux * wy - uy * wx;
      for (const i of [a, b, c]) { VN[i] += nx; VN[i + 1] += ny; VN[i + 2] += nz; }
      const s = Math.hypot(nx, ny, nz) || 1;
      N[3 * f] = nx / s; N[3 * f + 1] = ny / s; N[3 * f + 2] = nz / s;
    }
    for (let i = 0; i < nv; i++) {
      const s = Math.hypot(VN[3 * i], VN[3 * i + 1], VN[3 * i + 2]) || 1;
      VN[3 * i] /= s; VN[3 * i + 1] /= s; VN[3 * i + 2] /= s;
    }
    let radius = 0, zmin = Infinity, zmax = -Infinity;
    for (let i = 0; i < nv; i++) {
      radius = Math.max(radius, Math.hypot(V[3 * i], V[3 * i + 1]));
      zmin = Math.min(zmin, V[3 * i + 2]); zmax = Math.max(zmax, V[3 * i + 2]);
    }
    const sx = new Float32Array(nv), sy = new Float32Array(nv), sd = new Float32Array(nv);
    const lit = new Float32Array(nv);                               // each corner's light
    const p = [0, 0, 0], n = [0, 0, 0];

    function render(v) {
      const { data, depth, W, H, k } = v.raster();
      for (let i = 0; i < nv; i++) {
        v.project(V[3 * i], V[3 * i + 1], V[3 * i + 2], p);
        sx[i] = p[0] * k; sy[i] = p[1] * k; sd[i] = p[2];
        v.turn(VN[3 * i], VN[3 * i + 1], VN[3 * i + 2], n);
        lit[i] = 0.45 + 0.55 * Math.max(0, n[0] * LIGHT[0] + n[1] * LIGHT[1] + n[2] * LIGHT[2]);
      }
      for (let f = 0; f < nf; f++) {
        v.turn(N[3 * f], N[3 * f + 1], N[3 * f + 2], n);
        if (n[2] >= 0) continue;                                     // faces away from us
        const [R, G, Bl] = palette[lobe[f]];
        const a = F[3 * f], b = F[3 * f + 1], c = F[3 * f + 2];
        const la = lit[a], lb = lit[b], lc = lit[c];
        const ax = sx[a], ay = sy[a], az = sd[a], bx = sx[b], by = sy[b], bz = sd[b];
        const cx = sx[c], cy = sy[c], cz = sd[c];
        const area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax);
        if (area === 0) continue;
        const inv = 1 / area;
        const x0 = Math.max(0, Math.floor(Math.min(ax, bx, cx))), x1 = Math.min(W - 1, Math.ceil(Math.max(ax, bx, cx)));
        const y0 = Math.max(0, Math.floor(Math.min(ay, by, cy))), y1 = Math.min(H - 1, Math.ceil(Math.max(ay, by, cy)));
        for (let y = y0; y <= y1; y++) {
          const py = y + 0.5;
          for (let x = x0; x <= x1; x++) {
            const px = x + 0.5;
            const wa = ((bx - px) * (cy - py) - (by - py) * (cx - px)) * inv;
            const wb = ((cx - px) * (ay - py) - (cy - py) * (ax - px)) * inv;
            const wc = 1 - wa - wb;
            if (wa < -1e-4 || wb < -1e-4 || wc < -1e-4) continue;    // outside the triangle
            const z = wa * az + wb * bz + wc * cz;
            const j = y * W + x;
            if (z < depth[j]) {
              const l = wa * la + wb * lb + wc * lc;
              depth[j] = z;
              data[4 * j] = R * l; data[4 * j + 1] = G * l; data[4 * j + 2] = Bl * l; data[4 * j + 3] = 255;
            }
          }
        }
      }
      v.blit();
    }

    window.brain3d = window.Spin3D.create(canvas, {
      radius, zmin, zmax,
      angle: 90, tilt: 10, tiltMin: -30, tiltMax: 60,              // first seen from the left
      motion: { spin: 15 },
      margin: { left: 4, right: 4, top: 8, bottom: 30 },
      maxRatio: 2,                                                  // about 15 ms a frame
      render
    });
  }
  if (document.readyState === "complete") hook(); else window.addEventListener("load", hook);
})();
