// Framespace Showcase core: the object list, wireframes and box maths. No screen code in here.
// The wireframe format is the headset's (native/scripts/main.gd): everything is drawn on a unit box and scaled by dims.
import * as THREE from 'three';

export const COLORS = { box: 0x00e5ff, sphere: 0x7cff6b, cylinder: 0xffb020, cone: 0xff5ad1 };
// Same names as the headset's pens, so doodles keep their colour both ways.
export const PEN = { green: 0x39d353, red: 0xff3b3b, darkblue: 0x1f4fd1, black: 0x000000, grey: 0x5f6368, yellow: 0xffd60a, lightblue: 0x7fd4ff, white: 0xffffff };
const INSET = 0.004;
const num = (v) => typeof v === 'number' && Number.isFinite(v);
const nums = (a, n) => Array.isArray(a) && a.length === n && a.every(num);

// ------------------------------------------------------------------ objects.csv
function groups(text, n) {
  return String(text || '').trim().split(/\s+/).map(g => g.split('/').map(Number)).filter(g => g.length === n && g.every(num));
}

function parseParts(text, L, H, W) {
  const parts = [], solids = [], u = x => 0.5 - x / L, v = y => y / H - 0.5, w = z => z / W - 0.5;
  for (const tok of String(text || '').trim().split(/\s+/)) {
    const [k, val] = tok.split(':');
    const n = groups(val, k === 'w' ? 5 : 6)[0];
    if (!n) continue;
    if (k === 'b' || k === 's' || k === 'c') {
      const b = [u(n[0] + n[3] / 2), v(n[1] + n[5] / 2), w(n[2] + n[4] / 2), n[3] / 2 / L, n[5] / 2 / H, n[4] / 2 / W];
      if (k !== 'c') parts.push(['b', ...b]);
      if (k !== 'b') solids.push(b);
    } else if (k === 'l') parts.push(['l', u(n[0]), v(n[1]), w(n[2]), u(n[3]), v(n[4]), w(n[5])]);
    else if (k === 'w') parts.push(['w', u(n[0]), v(n[1]), w(n[2]), n[3] / 2 / L, n[3] / 2 / H, n[4] / 2 / W]);
  }
  return { parts, solids };
}

export function parseObjects(text) {
  const out = [];
  let header = null, cat = 'Objects';
  for (const raw of text.split('\n')) {
    const line = raw.trim();
    if (line.startsWith('#=')) { cat = line.slice(2).trim(); continue; }
    if (!line || line.startsWith('#')) continue;
    const cells = line.split(',').map(c => c.trim());
    if (!header) { header = cells.map(c => c.toLowerCase()); continue; }
    const row = Object.fromEntries(header.map((h, i) => [h, cells[i] || '']));
    const m = k => Number(row[k] || NaN) / 1000, type = (row.shape || '').toLowerCase();
    const dims = type === 'box' ? { x: m('length_mm'), y: m('height_mm'), z: m('width_mm') }
      : type === 'sphere' ? { r: m('diameter_mm') / 2 }
      : type === 'cylinder' || type === 'cone' ? { r: m('diameter_mm') / 2, h: m('height_mm') } : null;
    if (!row.name || !dims || !Object.values(dims).every(v => v > 0)) continue;
    const item = { label: row.name, type, dims, cat, outline: {} };
    if (type === 'box') {
      const L = dims.x * 1000, H = dims.y * 1000, W = dims.z * 1000, o = item.outline;
      if (row.outline || row.parts) {
        const pts = groups(row.outline, 2).map(p => [0.5 - p[0] / L, p[1] / H - 0.5]), ex = parseParts(row.parts, L, H, W);
        if (pts.length >= 3 || ex.parts.length || ex.solids.length) Object.assign(o, {
          pts: pts.length >= 3 ? pts : [],
          wheels: groups(row.wheels, 2).map(p => [0.5 - p[0] / L, p[1] / 2 / L, p[1] / 2 / H]),
          inner: groups(row.inner, 5).map(p => [0.5 - (p[0] + p[2]) / L, 0.5 - p[0] / L, p[1] / H - 0.5, (p[1] + p[4]) / H - 0.5, p[3] / 2 / W]),
          ...ex,
        });
      }
      const mt = (row.mount || '').toLowerCase();
      if (mt === 'board') o.board = true; else if (mt === 'is-wall') o.wall = true;
      else if (['wall', 'ceiling', 'wallfloor'].includes(mt)) o.mount = mt;
      const hz = (row.hitch || '').split(/\s+/).map(t => t.split(':')).filter(t => t.length === 2)
        .map(([k, v]) => [k, ...v.split('/').map(Number)]).filter(h => ['tow', 'ball', 'fifth', 'pin'].includes(h[0]) && h.length === 3 && num(h[1]) && num(h[2]))
        .map(([k, x, y]) => [k, 0.5 - x / L, y / H - 0.5]);
      if (hz.length) o.hitch = hz;
    }
    out.push(item);
  }
  return out;
}

// ------------------------------------------------------------------ wireframes
export function scaleOf(type, d) {
  return type === 'box' ? new THREE.Vector3(d.x, d.y, d.z) : type === 'sphere' ? new THREE.Vector3(2 * d.r, 2 * d.r, 2 * d.r) : new THREE.Vector3(2 * d.r, d.h, 2 * d.r);
}
function boxEdges(v, c, h) {
  const p = (x, y, z) => [c[0] + h[0] * x, c[1] + h[1] * y, c[2] + h[2] * z];
  for (const a of [-1, 1]) for (const b of [-1, 1]) {
    v.push(...p(-1, a, b), ...p(1, a, b), ...p(a, -1, b), ...p(a, 1, b), ...p(a, b, -1), ...p(a, b, 1));
  }
}
function circle(v, fn, n) { for (let i = 0; i < n; i++) v.push(...fn(i / n * Math.PI * 2), ...fn((i + 1) / n * Math.PI * 2)); }

/** Line-segment endpoints (x,y,z per point) on the unit box. */
export function wirePoints(type, o = {}) {
  const v = [], { sin, cos } = Math;
  if (type === 'sphere') {
    circle(v, t => [cos(t) / 2, sin(t) / 2, 0], 32); circle(v, t => [cos(t) / 2, 0, sin(t) / 2], 32); circle(v, t => [0, cos(t) / 2, sin(t) / 2], 32);
    return v;
  }
  if (type === 'cylinder' || type === 'cone') {
    circle(v, t => [cos(t) / 2, -0.5, sin(t) / 2], 32);
    if (type === 'cylinder') circle(v, t => [cos(t) / 2, 0.5, sin(t) / 2], 32);
    for (let k = 0; k < 8; k++) { const t = k / 8 * Math.PI * 2, x = cos(t) / 2, z = sin(t) / 2; v.push(x, -0.5, z, ...(type === 'cone' ? [0, 0.5, 0] : [x, 0.5, z])); }
    return v;
  }
  const pts = o.pts || [], poly = o.poly || [];
  for (const z of [-0.5, 0.5]) pts.forEach((a, i) => { const b = pts[(i + 1) % pts.length]; v.push(a[0], a[1], z, b[0], b[1], z); });
  for (const a of pts) v.push(a[0], a[1], -0.5, a[0], a[1], 0.5);
  for (const b of o.inner || []) boxEdges(v, [(b[0] + b[1]) / 2, (b[2] + b[3]) / 2, 0], [(b[1] - b[0]) / 2, (b[3] - b[2]) / 2, b[4]]);
  for (const p of o.parts || []) {
    if (p[0] === 'b') boxEdges(v, p.slice(1, 4), p.slice(4));
    else if (p[0] === 'l') v.push(...p.slice(1));
    else if (p[0] === 'w') {
      const [, u, y, z, ru, rv, t] = p;
      for (const s of [z - t, z + t]) circle(v, a => [u + cos(a) * ru, y + sin(a) * rv, s], 16);
      for (let k = 0; k < 4; k++) { const a = k * Math.PI / 4; v.push(u + cos(a) * ru, y + sin(a) * rv, z, u - cos(a) * ru, y - sin(a) * rv, z); }
    }
  }
  poly.forEach((a, i) => {
    const b = poly[(i + 1) % poly.length];
    for (const y of [-0.5, 0.5]) v.push(a[0], y, a[1], b[0], y, b[1]);
    v.push(a[0], -0.5, a[1], a[0], 0.5, a[1]);
  });
  if (o.mesh?.v) {
    const seen = new Set();
    for (const f of o.mesh.f) f.forEach((a, i) => {
      const b = f[(i + 1) % f.length], k = Math.min(a, b) + '_' + Math.max(a, b);
      if (!seen.has(k)) { seen.add(k); v.push(...o.mesh.v[a], ...o.mesh.v[b]); }
    });
  }
  for (const [u, ru, rv] of v.length ? o.wheels || [] : []) for (const z of [-0.45, 0.45]) circle(v, a => [u + cos(a) * ru, -0.5 + rv + sin(a) * rv, z], 24);
  if (!v.length) boxEdges(v, [0, 0, 0], [0.5, 0.5, 0.5]);
  return v;
}

/** The object's solid body at real size: hides lines behind it, and is what a finger picks. null = lines only. */
export function solidGeometry(type, dims, o = {}) {
  const s = scaleOf(type, dims);
  if (type === 'sphere') return new THREE.SphereGeometry(dims.r - INSET, 24, 16);
  if (type === 'cylinder') return new THREE.CylinderGeometry(dims.r - INSET, dims.r - INSET, dims.h - INSET, 24);
  if (type === 'cone') return new THREE.ConeGeometry(dims.r - INSET, dims.h - INSET, 24);
  const tri = [];
  const box = (c, h) => {
    const g = new THREE.BoxGeometry(...[0, 1, 2].map(i => Math.max(0.001, 2 * (h[i] * s.getComponent(i) - INSET)))).toNonIndexed();
    const a = g.attributes.position.array;
    for (let i = 0; i < a.length; i += 3) tri.push(a[i] + c[0] * s.x, a[i + 1] + c[1] * s.y, a[i + 2] + c[2] * s.z);
  };
  const prism = (flat, half, to3) => {
    const p = flat.map(q => new THREE.Vector2(...q));
    for (const f of THREE.ShapeUtils.triangulateShape(p, [])) for (const a of [-half, half]) for (const i of f) tri.push(...to3(p[i], a));
    p.forEach((a, i) => { const b = p[(i + 1) % p.length]; for (const [q, z] of [[a, -half], [b, -half], [b, half], [a, -half], [b, half], [a, half]]) tri.push(...to3(q, z)); });
  };
  const solids = o.solids || [], pts = solids.length ? [] : o.pts || [];
  for (const b of solids) box(b.slice(0, 3), b.slice(3));
  if (pts.length >= 3) prism(pts.map(p => [p[0] * s.x, p[1] * s.y]), Math.max(0.001, s.z / 2 - INSET), (q, z) => [q.x, q.y, z]);
  for (const p of o.parts || []) if (p[0] === 'b') box(p.slice(1, 4), p.slice(4));
  if ((o.poly || []).length >= 3) prism(o.poly.map(p => [p[0] * s.x, p[1] * s.z]), Math.max(0.001, s.y / 2 - INSET), (q, y) => [q.x, y, q.y]);
  if (!tri.length) {
    if (o.mesh?.v || (o.parts || []).length) return null;
    box([0, 0, 0], [0.5, 0.5, 0.5]);
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(tri, 3));
  return g;
}

// ------------------------------------------------------------------ stacks ride along (same rules as the headset's riders_of)
const V = a => new THREE.Vector3(...a), HITCH = { ball: 'tow', pin: 'fifth' };
const mountOf = d => (d.type === 'box' && d.outline?.mount) || '';
const bottomOf = d => d.position[1] - scaleOf(d.type, d.dims).y / 2;
/** Height of d's top at (x, z), no higher than maxY for hollow things (a container's floor, not its roof). null = not over it. */
export function topAt(d, x, z, maxY) {
  const s = scaleOf(d.type, d.dims), q = new THREE.Quaternion(...d.quaternion), e = new THREE.Matrix4().makeRotationFromQuaternion(q).elements;
  let best = null;
  for (const b of d.outline?.solids?.length ? d.outline.solids : [[0, 0, 0, 0.5, 0.5, 0.5]]) {
    const c = new THREE.Vector3(b[0] * s.x, b[1] * s.y, b[2] * s.z).applyQuaternion(q).add(V(d.position));
    const h = [b[3] * s.x, b[4] * s.y, b[5] * s.z], ext = i => Math.abs(e[i]) * h[0] + Math.abs(e[4 + i]) * h[1] + Math.abs(e[8 + i]) * h[2];
    if (Math.abs(x - c.x) > ext(0) || Math.abs(z - c.z) > ext(2)) continue;
    const t = c.y + ext(1);
    if (t <= maxY && (best === null || t > best)) best = t;
  }
  return best;
}
function hitchPoints(d, kind) {
  const s = scaleOf(d.type, d.dims), q = new THREE.Quaternion(...d.quaternion);
  return (d.type === 'box' && d.outline?.hitch || []).filter(h => h[0] === kind).map(h => new THREE.Vector3(h[1] * s.x, h[2] * s.y, 0).applyQuaternion(q).add(V(d.position)));
}
function hitched(base, r) {
  return Object.entries(HITCH).some(([a, b]) => hitchPoints(r, a).some(p => hitchPoints(base, b).some(t => Math.hypot(p.x - t.x, p.z - t.z) < 0.05)));
}
function touches(base, r) {
  const h = scaleOf(base.type, base.dims).multiplyScalar(0.5), p = V(r.position).sub(V(base.position)).applyQuaternion(new THREE.Quaternion(...base.quaternion).invert());
  return p.distanceTo(p.clone().clamp(h.clone().negate(), h)) <= Math.max((r.dims.z || 0) / 2, scaleOf(r.type, r.dims).y / 2) + 0.03;
}
/** Everything that moves with s: what stands on it, what stands on that, trailers hitched to it, things mounted on it.
 *  Pinned things stay put. alsoOn(base, r) = extra "is r standing on base?" test, used with the real 3D shapes. */
export function ridersOf(all, s, alsoOn = () => false) {
  const out = [], todo = [s];
  while (todo.length) {
    const base = todo.pop(), bm = mountOf(base);
    for (const r of all) {
      if (r === s || r.pinned || out.includes(r)) continue;
      const rm = mountOf(r), low = bottomOf(r);
      let on = hitched(base, r) || (['wall', 'ceiling'].includes(rm) && !['wall', 'ceiling'].includes(bm) && touches(base, r));
      if (!on && low >= bottomOf(base) + 0.005) {
        const top = topAt(base, r.position[0], r.position[2], low + 0.04);
        on = (top !== null && Math.abs(low - top) < 0.03) || alsoOn(base, r);
      }
      if (on) { out.push(r); todo.push(r); }
    }
  }
  return out;
}

// ------------------------------------------------------------------ cameras
/** How far back a camera has to be to fit every point. dir = from the middle towards the camera; tx, ty = tan of half the view. */
export function fitDistance(points, c, dir, tx, ty) {
  const d = dir.clone().normalize(), r = new THREE.Vector3().crossVectors(new THREE.Vector3(0, 1, 0), d);
  if (r.length() < 1e-4) r.set(1, 0, 0); r.normalize();
  const u = new THREE.Vector3().crossVectors(d, r);
  return points.reduce((m, p) => { const q = p.clone().sub(c); return Math.max(m, q.dot(d) + Math.max(Math.abs(q.dot(r)) / tx, Math.abs(q.dot(u)) / ty)); }, 0);
}
/** Which way the phone's back camera points, from its motion sensors: y up, level with the ground, compass direction arbitrary. */
export function phoneQuaternion(alpha, beta, gamma, screenDeg = 0) {
  const k = Math.PI / 180;
  return new THREE.Quaternion().setFromEuler(new THREE.Euler(beta * k, alpha * k, -gamma * k, 'YXZ'))
    .multiply(new THREE.Quaternion(-Math.SQRT1_2, 0, 0, Math.SQRT1_2))
    .multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, 1), -screenDeg * k));
}
export const yawOf = q => new THREE.Euler().setFromQuaternion(q, 'YXZ').y;
/** The back cameras, widest first. known = real lens data from the Android app: [{ id, tan }], tan = half the long side's view. */
export function rankLenses(devices, known = []) {
  const back = devices.filter(d => d.kind === 'videoinput' && !/front|user|selfie/i.test(d.label));
  return back.map((d, i) => {
    const id = /camera2?\s*(\d+)/i.exec(d.label)?.[1], k = known.find(x => String(x.id) === id);
    // No lens data (plain browser): camera 0 is the main one. The next back camera is usually the ultrawide.
    return { deviceId: d.deviceId, key: d.label || 'camera ' + i, tan: k?.tan || ((id ?? String(i)) === '0' ? 0.67 : 1.2), sure: !!k, i };
  }).sort((a, b) => b.tan - a.tan || a.i - b.i);
}

// ------------------------------------------------------------------ Box it
export const CLOSE_M = 0.15, SQUARE_DEG = 5;
const flat = p => new THREE.Vector2(p.x, p.z);

/** Where the next corner goes: the first corner when you're close to it, or squared up when within 5° of 90°. */
export function snapCorner(corners, p) {
  // Small objects get a smaller catch, so their 4th corner doesn't close the shape by accident.
  const near = Math.min(CLOSE_M, ...corners.slice(1).map((c, i) => 0.4 * c.distanceTo(corners[i])));
  if (corners.length >= 3 && flat(p).distanceTo(flat(corners[0])) < near) return { p: corners[0].clone(), close: true };
  const out = p.clone();
  if (corners.length >= 2) {
    const b = flat(corners.at(-1)), e = b.clone().sub(flat(corners.at(-2))).normalize(), d = flat(p).sub(b);
    const along = d.dot(e), side = d.x * -e.y + d.y * e.x;
    if (Math.abs(Math.atan2(along, Math.abs(side))) < SQUARE_DEG * Math.PI / 180) {
      out.x = b.x - e.y * side; out.z = b.y + e.x * side;
      // 4th corner of a rectangle: line up with the first corner too.
      if (corners.length === 3) {
        const a = flat(corners[0]).sub(b), s0 = a.x * -e.y + a.y * e.x;
        if (Math.abs(s0 - side) < 0.08) { out.x = b.x - e.y * s0; out.z = b.y + e.x * s0; }
      }
    }
  }
  return { p: out, close: false };
}

/** Height you're pointing at: where the view ray crosses the near side of the outline (or a post in its middle). */
export function heightFromRay(corners, o, d) {
  const base = corners[0].y, O = flat(o), D = flat(d), n = corners.length;
  let best = Infinity;
  for (let i = 0; i < n; i++) {
    const a = flat(corners[i]), e = flat(corners[(i + 1) % n]).sub(a), den = D.x * e.y - D.y * e.x;
    if (Math.abs(den) < 1e-9) continue;
    const r = a.clone().sub(O), t = (r.x * e.y - r.y * e.x) / den, k = (r.x * D.y - r.y * D.x) / den;
    if (t > 0.05 && k >= 0 && k <= 1) best = Math.min(best, t);
  }
  if (best === Infinity) {
    const c = corners.reduce((s, p) => s.add(flat(p)), new THREE.Vector2()).divideScalar(n).sub(O), l = c.length();
    const toward = D.dot(c) / (l || 1);
    if (toward < 0.05) return null;
    best = l / toward;
  }
  return THREE.MathUtils.clamp(o.y + d.y * best - base, 0.01, 6);
}

export function polyArea(pts) { return Math.abs(pts.reduce((s, a, i) => { const b = pts[(i + 1) % pts.length]; return s + a[0] * b[1] - b[0] * a[1]; }, 0)) / 2; }

/** Corners + height -> a headset object, its longest side along x so length and width read true. null = too small. */
export function makeBox(corners, height) {
  const n = corners.length;
  if (n < 3) return null;
  let long = new THREE.Vector2(1, 0), ll = 0;
  corners.forEach((c, i) => { const e = flat(corners[(i + 1) % n]).sub(flat(c)); if (e.length() > ll) { ll = e.length(); long = e.clone().normalize(); } });
  const yaw = Math.atan2(-long.y, long.x);
  const loc = corners.map(c => [c.x * long.x + c.z * long.y, -c.x * long.y + c.z * long.x]);
  const xs = loc.map(p => p[0]), zs = loc.map(p => p[1]);
  const x0 = Math.min(...xs), x1 = Math.max(...xs), z0 = Math.min(...zs), z1 = Math.max(...zs), w = x1 - x0, dd = z1 - z0;
  if (w < 0.01 || dd < 0.01 || polyArea(loc) < 1e-4) return null;
  const cx = (x0 + x1) / 2, cz = (z0 + z1) / 2, h = Math.max(0.01, Math.round(height * 1000) / 1000);
  const poly = loc.map(p => [(p[0] - cx) / w, (p[1] - cz) / dd]);
  return {
    type: 'box', dims: { x: w, y: h, z: dd },
    outline: { poly, hull: poly.flatMap(([u, t]) => [[u, -0.5, t], [u, 0.5, t]]), vfrac: polyArea(loc) / (w * dd) },
    position: [cx * long.x - cz * long.y, corners[0].y + h / 2, cx * long.y + cz * long.x],
    quaternion: [0, Math.sin(yaw / 2), 0, Math.cos(yaw / 2)],
  };
}

// ------------------------------------------------------------------ rooms in, rooms out
const KEYS = { box: ['x', 'y', 'z'], sphere: ['r'], cylinder: ['r', 'h'], cone: ['r', 'h'] };
export function goodDims(type, d) { return !!KEYS[type] && !!d && KEYS[type].every(k => num(d[k]) && d[k] > 0 && d[k] <= 1000); }
/** A saved room from the headset (or a file), or null when it isn't one. Unknown fields are kept for the trip back. */
export function readRoom(d) {
  if (!d || typeof d !== 'object' || !Array.isArray(d.shapes)) return null;
  const shapes = d.shapes.filter(s => s && goodDims(s.type, s.dims) && nums(s.position, 3) && nums(s.quaternion, 4))
    .map(s => ({ ...s, name: String(s.name || 'Object'), outline: s.outline && typeof s.outline === 'object' ? s.outline : {} }));
  if (d.shapes.length && !shapes.length) return null;
  const ok = p => nums(p, 3);
  return {
    ...d, id: String(d.id || crypto.randomUUID()), name: String(d.name || 'Room'), shapes,
    measurements: (Array.isArray(d.measurements) ? d.measurements : []).filter(m => m && Array.isArray(m.points) && m.points.length && m.points.every(ok)),
    drawings: (Array.isArray(d.drawings) ? d.drawings : []).filter(s => s && Array.isArray(s.points) && s.points.every(ok)),
  };
}

export function fmt(m, units = 'metric') {
  if (units === 'imperial') { const i = m / 0.0254; return i < 36 ? i.toFixed(1) + ' in' : `${Math.floor(i / 12)} ft ${(i % 12).toFixed(1)} in`; }
  return m < 1 ? (m * 100).toFixed(1) + ' cm' : m.toFixed(2) + ' m';
}
export function fmtDims(type, d, units) {
  return type === 'box' ? `${fmt(d.x, units)} × ${fmt(d.z, units)} × ${fmt(d.y, units)} high` : type === 'sphere' ? `Ø ${fmt(2 * d.r, units)}` : `Ø ${fmt(2 * d.r, units)} × ${fmt(d.h, units)} high`;
}
/** "Shelf" -> "Shelf 02" when Shelf is taken, like the headset. */
export function copyName(base, taken) {
  if (!taken.includes(base)) return base;
  const stem = base.replace(/ \d{2,}$/, '');
  const used = taken.filter(t => t.startsWith(stem + ' ') && /^\d{2,}$/.test(t.slice(stem.length + 1))).map(t => Number(t.slice(stem.length + 1)));
  return `${stem} ${String(Math.max(1, ...used) + 1).padStart(2, '0')}`;
}
