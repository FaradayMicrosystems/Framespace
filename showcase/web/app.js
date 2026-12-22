// Framespace Showcase: Framespace rooms on an Android phone, in AR or as a 3D view.
import * as THREE from 'three';
import { LineSegments2 } from './vendor/lines/LineSegments2.js';
import { LineSegmentsGeometry } from './vendor/lines/LineSegmentsGeometry.js';
import { LineMaterial } from './vendor/lines/LineMaterial.js';
import * as C from './core.js';

const $ = id => document.getElementById(id), V3 = THREE.Vector3;
const el = (tag, props = {}, ...kids) => { const e = Object.assign(document.createElement(tag), props); e.append(...kids.filter(k => k != null)); return e; };
const btn = (label, onclick, cls = '') => el('button', { textContent: label, onclick, className: cls });

// ================================================================ storage on this phone
const db = new Promise((ok, no) => { const r = indexedDB.open('showcase', 1); r.onupgradeneeded = () => r.result.createObjectStore('kv'); r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); });
const store = async (mode, fn) => { const s = (await db).transaction('kv', mode).objectStore('kv'), r = fn(s); return new Promise((ok, no) => { r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); }); };
const get = k => store('readonly', s => s.get(k)), put = (k, v) => store('readwrite', s => s.put(v, k)), del = k => store('readwrite', s => s.delete(k));
navigator.storage?.persist?.().catch(() => {});

let palette = [], customs = [], info = { version: '', native: false };
let room = null, shapes = [], sel = null, undoStack = [];
let mode = 'edit';                // place | edit | moveroom | box | height | tape | pen
let wide = null;                  // the wide camera: stand still and look around the real room
let penColor = 'yellow', stroke = null;
const PEN_OUT = 1;                // doodles hang this far out from the phone (m)
let ar = null;                    // the AR session and its tracking state
let corners = [], tapeStart = null, aim = null;

// ================================================================ scene
const renderer = new THREE.WebGLRenderer({ canvas: $('view'), antialias: true, alpha: true });
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.xr.enabled = true;
renderer.xr.setReferenceSpaceType('local');
const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(60, 1, 0.02, 200), content = new THREE.Group(), draft = new THREE.Group(), marks = new THREE.Group();
scene.add(content); content.add(marks, draft);
const floorGrid = new THREE.GridHelper(20, 20, 0x35605c, 0x1c3331);
scene.add(floorGrid);
const reticle = new THREE.Mesh(new THREE.RingGeometry(0.05, 0.06, 40).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({ color: 0xffe14d, side: THREE.DoubleSide, depthTest: false, transparent: true }));
reticle.renderOrder = 20; reticle.visible = false; scene.add(reticle);
const occMat = new THREE.MeshBasicMaterial({ colorWrite: false, side: THREE.DoubleSide });
const lineMats = new Map();
function lineMat(color, width = 2.5, faint = false) {
  const k = `${color}|${width}|${faint}`;
  if (!lineMats.has(k)) lineMats.set(k, new LineMaterial({ color, linewidth: width, transparent: true, opacity: faint ? 0.3 : 1, depthTest: !faint }));
  return lineMats.get(k);
}
const wireCache = new Map();
function wireGeo(type, outline) {
  const k = type + JSON.stringify(outline || {});
  if (!wireCache.has(k)) wireCache.set(k, new LineSegmentsGeometry().setPositions(C.wirePoints(type, outline)));
  return wireCache.get(k);
}
function lines(pts, color, width, faint) { const l = new LineSegments2(new LineSegmentsGeometry().setPositions(pts), lineMat(color, width, faint)); l.renderOrder = 10; l.frustumCulled = false; l.userData.own = true; return l; }
function label(text, color = '#ffe14d') {
  const cv = document.createElement('canvas'), g = cv.getContext('2d'), rows = text.split('\n'), f = '600 40px system-ui,sans-serif';
  g.font = f;
  cv.width = Math.ceil(Math.max(...rows.map(r => g.measureText(r).width))) + 40; cv.height = rows.length * 50 + 20;
  g.font = f; g.fillStyle = 'rgba(11,20,22,.85)'; g.beginPath(); g.roundRect(0, 0, cv.width, cv.height, 16); g.fill();
  g.fillStyle = color; g.textBaseline = 'middle'; rows.forEach((r, i) => g.fillText(r, 20, 36 + i * 50));
  const tex = new THREE.CanvasTexture(cv); tex.colorSpace = THREE.SRGBColorSpace;
  const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: tex, depthTest: false, transparent: true }));
  s.renderOrder = 30; s.userData = { own: true, w: cv.width / 1000, h: cv.height / 1000 };
  return s;
}
function wipe(g) { for (const c of [...g.children]) { g.remove(c); if (c.userData.own) { c.geometry && !c.isSprite && c.geometry.dispose(); c.material.map?.dispose(); if (c.isSprite) c.material.dispose(); } } }

class Shape {
  constructor(d) {
    this.d = d; this.group = new THREE.Group(); this.group.userData.shape = this;
    this.wire = new LineSegments2(wireGeo(d.type, d.outline), lineMat(C.COLORS[d.type])); this.wire.renderOrder = 10;
    this.group.add(this.wire);
    const g = C.solidGeometry(d.type, d.dims, d.outline), s = C.scaleOf(d.type, d.dims);
    this.solid = new THREE.Mesh(g || new THREE.BoxGeometry(s.x, s.y, s.z), occMat); this.solid.renderOrder = -10;
    this.linesOnly = !g; this.hides();
    this.group.add(this.solid);
    this.wire.scale.copy(s);
    this.sync(); content.add(this.group);
  }
  get hollow() { return !!this.d.outline?.solids?.length; }
  /** Layer 1 = can be picked but hides nothing: line-only objects, and (in the 3D view) containers, so you can see inside. */
  hides() { this.solid.layers.set(this.linesOnly || (this.hollow && !ar && !wide) ? 1 : 0); }
  get half() { return C.scaleOf(this.d.type, this.d.dims).y / 2; }
  get locked() { return !!this.d.pinned; }
  sync() { this.group.position.fromArray(this.d.position); this.group.quaternion.fromArray(this.d.quaternion); this.group.updateMatrix(); this.group.visible = !this.d.hidden; }
  store() { this.group.updateMatrix(); this.d.position = this.group.position.toArray(); this.d.quaternion = this.group.quaternion.toArray(); }
  paint() { this.wire.material = lineMat(this === sel ? 0xffffff : C.COLORS[this.d.type], this === sel ? 4 : 2.5); }
  free() { content.remove(this.group); this.solid.geometry.dispose(); }
}

function showRoom(keepSel) {
  shapes.forEach(s => s.free());
  shapes = room ? room.shapes.map(d => new Shape(d)) : [];
  sel = keepSel ? shapes.find(s => s.d.name === keepSel) || null : null;
  shapes.forEach(s => s.paint());
  showMarks(); dock();
}
function showMarks() {
  wipe(marks);
  if (!room) return;
  for (const m of room.measurements) {
    const p = m.points.map(q => new V3(...q));
    if (m.type === 'height') p.push(new V3(p[0].x, 0, p[0].z));
    const seg = [], closed = m.type === 'area';
    for (let i = 0; i + 1 < p.length; i++) seg.push(...p[i].toArray(), ...p[i + 1].toArray());
    if (closed) seg.push(...p.at(-1).toArray(), ...p[0].toArray());
    if (!seg.length) continue;
    marks.add(lines(seg, m.type === 'cable' ? 0xffb020 : 0xffe14d, 3));
    const len = m.distance_m ?? p.slice(1).reduce((s, q, i) => s + q.distanceTo(p[i]), 0);
    const text = m.type === 'angle' ? `${Number(m.angle_deg || 0).toFixed(1)}°` : m.type === 'circle' ? `Ø ${C.fmt(m.diameter_m || 0, room.units)}` : m.area_m2 ? `${m.area_m2.toFixed(2)} m²` : C.fmt(len, room.units);
    const s = label(text); s.position.copy(p[0]).lerp(p[1], 0.5); s.position.y += 0.05; marks.add(s);
  }
  for (const d of room.drawings) {
    const on = d.board ? shapes.find(s => s.d.name === d.board) : null, seg = [];   // whiteboard drawings are stored relative to their board
    if (d.board && !on) continue;
    const pt = on ? d.points.map(p => new V3(...p).applyMatrix4(on.group.matrix).toArray()) : d.points;
    if (on?.d.hidden) continue;
    for (let i = 0; i + 1 < pt.length; i++) seg.push(...pt[i], ...pt[i + 1]);
    if (seg.length) marks.add(lines(seg, C.PEN[d.color] ?? 0xffffff, 5));
  }
  if (sel) {
    const s = label(`${sel.d.name}${sel.locked ? ' (pinned)' : ''}\n${C.fmtDims(sel.d.type, sel.d.dims, room.units)}`, '#ffffff');
    s.position.copy(sel.group.position); s.position.y += sel.half + 0.12; sel.tag = s; marks.add(s);
  }
}

// ================================================================ changes: undo + save
let saveT = 0;
const snap = () => JSON.stringify({ shapes: room.shapes, measurements: room.measurements, drawings: room.drawings });
function before() { undoStack.push(snap()); if (undoStack.length > 40) undoStack.shift(); }
function changed() { room.edited = true; room.phone_updated = new Date().toISOString(); clearTimeout(saveT); saveT = setTimeout(saveRoom, 400); showMarks(); dock(); }
async function saveRoom() { clearTimeout(saveT); if (room) await put('room:' + room.id, room).catch(() => toast("Couldn't save. Is the phone's storage full?")); }
$('undo').onclick = () => {
  if (mode === 'box' && corners.length) { corners.pop(); return; }
  if (mode === 'height') { setMode('box', true); return; }
  if (mode === 'tape' && tapeStart) { tapeStart = null; return; }
  if (!undoStack.length) return toast('Nothing to undo.');
  Object.assign(room, JSON.parse(undoStack.pop())); showRoom(sel?.d.name); changed();
};
addEventListener('pagehide', saveRoom);
document.addEventListener('visibilitychange', () => { if (document.hidden) { saveRoom(); if (wide) stopWide(); } });   // let go of the camera when you leave the app

function select(s) { sel = s; shapes.forEach(x => x.paint()); showMarks(); dock(); }
function addShape(item, at, quiet) {
  if (!quiet) before();
  const names = room.shapes.map(s => s.name), h = C.scaleOf(item.type, item.dims).y, mt = item.outline?.mount;
  const p = at || (aim ? aim.clone() : new V3()), y = mt === 'wall' ? 1.4 : mt === 'ceiling' ? 2.4 - h / 2 : p.y + h / 2;
  const d = { name: C.copyName(item.label, names), type: item.type, dims: { ...item.dims }, orig_dims: { ...item.dims }, position: [p.x, y, p.z], quaternion: [0, 0, 0, 1], outline: structuredClone(item.outline || {}), pinned: false, hidden: false };
  if (item.position) { d.position = item.position; d.quaternion = item.quaternion; }
  room.shapes.push(d); const s = new Shape(d); shapes.push(s);
  if (quiet) return s;
  select(s); changed(); return s;
}
function removeSel() { before(); room.shapes.splice(room.shapes.indexOf(sel.d), 1); sel.free(); shapes.splice(shapes.indexOf(sel), 1); sel = null; changed(); }
// ---------------------------------------------------------------- stacks ride along
const down = new THREE.Raycaster(); down.layers.enable(1);
/** Is r standing on base's real 3D shape? Checks its middle and four spots around it, so things that hang over an edge count too. */
function standsOn(base, r) {
  const b = shapes.find(s => s.d === base), t = shapes.find(s => s.d === r); if (!b || !t) return false;
  const h = C.scaleOf(r.type, r.dims).multiplyScalar(0.35);
  content.updateMatrixWorld(true);
  return [[0, 0], [1, 1], [1, -1], [-1, 1], [-1, -1]].some(([x, z]) => {
    const p = new V3(x * h.x, 0, z * h.z).applyQuaternion(t.group.quaternion).add(t.group.position); p.y = t.group.position.y - t.half + 0.03;
    down.set(content.localToWorld(p), new V3(0, -1, 0)); down.far = 0.06;
    return down.intersectObject(b.solid).length > 0;
  });
}
/** Picks up s with everything on it. Call the result after moving s and the stack follows; .shapes = what rides. */
function carry(s) {
  const on = C.ridersOf(room.shapes, s.d, standsOn).map(d => shapes.find(x => x.d === d));
  s.group.updateMatrix(); const inv = s.group.matrix.clone().invert(), rel = on.map(r => { r.group.updateMatrix(); return inv.clone().multiply(r.group.matrix); });
  const go = () => { s.group.updateMatrix(); on.forEach((r, i) => { s.group.matrix.clone().multiply(rel[i]).decompose(r.group.position, r.group.quaternion, new V3()); }); };
  go.shapes = on; go.store = () => { go(); s.store(); on.forEach(r => r.store()); };
  return go;
}
const spin = (s, a) => s.group.quaternion.premultiply(new THREE.Quaternion().setFromAxisAngle(new V3(0, 1, 0), a));
function turnSel(deg) { before(); const c = carry(sel); spin(sel, deg * Math.PI / 180); c.store(); changed(); }
function liftSel(m) { before(); const c = carry(sel); sel.group.position.y = Math.max(sel.half, sel.group.position.y + m); c.store(); changed(); }
function copySel() {
  before(); const all = [sel, ...carry(sel).shapes], dx = C.scaleOf(sel.d.type, sel.d.dims).x + 0.1;
  const made = all.map(s => { const p = [...s.d.position]; p[0] += dx; return addShape({ ...s.d, label: s.d.name, position: p, quaternion: [...s.d.quaternion] }, null, true); });
  select(made[0]); changed();
}

// ================================================================ touch
const ray = new THREE.Raycaster(); ray.layers.enable(1);
const pts = new Map(); let drag = null, tapAt = null, pinch = null;
const orbit = { yaw: 0.7, pitch: 0.6, dist: 6, c: new V3(0, 0.5, 0), inside: false, fov: 60, view: 'Whole room' };
// Camera angles in the 3D view: [direction round the room, height angle]. Inside = stand in a corner with an extra-wide lens.
const VIEWS = { 'Whole room': [0.7, 0.6], Top: [0, Math.PI / 2 - 0.001], Front: [0, 0.05], Back: [Math.PI, 0.05], Left: [-Math.PI / 2, 0.05], Right: [Math.PI / 2, 0.05], Inside: null };
const INSIDE_FOV = 105;
function roomPoints() {
  const b = new THREE.Box3(); content.updateMatrixWorld(true);
  shapes.forEach(s => { if (!s.d.hidden) b.expandByObject(s.solid); });
  for (const m of [...room.measurements, ...room.drawings.filter(d => !d.board)]) for (const p of m.points) b.expandByPoint(new V3(...p));
  if (b.isEmpty()) b.set(new V3(-2, 0, -2), new V3(2, 1, 2));
  const { min: a, max: z } = b;
  return { b, pts: [a.x, z.x].flatMap(x => [a.y, z.y].flatMap(y => [a.z, z.z].map(w => new V3(x, y, w)))) };
}
function viewFrom(name) {
  const { b, pts: p } = roomPoints(), v = VIEWS[name]; orbit.view = name; orbit.inside = !v;
  if (v) {
    [orbit.yaw, orbit.pitch] = v; b.getCenter(orbit.c); orbit.fov = 60;
    const dir = new V3(Math.cos(v[1]) * Math.sin(v[0]), Math.sin(v[1]), Math.cos(v[1]) * Math.cos(v[0])), ty = Math.tan(Math.PI / 6) * 0.72;   // 0.72: clear of the buttons
    orbit.dist = THREE.MathUtils.clamp(C.fitDistance(p, orbit.c, dir, Math.tan(Math.PI / 6) * innerWidth / innerHeight * 0.92, ty), 1, 150);
  } else {                     // back in the corner, eye height, looking across the room
    orbit.eye = new V3(b.max.x + 0.4, 1.6, b.max.z + 0.4); orbit.fov = INSIDE_FOV;
    const m = b.getCenter(new V3()).sub(orbit.eye); orbit.look = [Math.atan2(-m.x, -m.z), THREE.MathUtils.clamp(Math.atan2(m.y, Math.hypot(m.x, m.z)), -0.6, 0.3)];
  }
  resize(); dock();
}
/** fov = the wide side of the view on a sideways phone, the tall side on an upright one. */
function aimCamera() {
  const { yaw, pitch, dist, c } = orbit;
  if (orbit.inside) { camera.position.copy(orbit.eye); camera.rotation.set(orbit.look[1], orbit.look[0], 0, 'YXZ'); }
  else { camera.position.set(c.x + dist * Math.cos(pitch) * Math.sin(yaw), c.y + dist * Math.sin(pitch), c.z + dist * Math.cos(pitch) * Math.cos(yaw)); camera.lookAt(c); }
  camera.updateMatrixWorld();
}
function eyeCam() { return ar ? ar.cam : camera; }
function fingerRay(e) { ray.setFromCamera(new THREE.Vector2(e.clientX / innerWidth * 2 - 1, 1 - e.clientY / innerHeight * 2), eyeCam()); return ray; }
/** What you tapped. Things inside a container win over the container itself. */
function pick(e) {
  const hit = fingerRay(e).intersectObjects(shapes.filter(s => !s.d.hidden).map(s => s.solid)).map(h => h.object.parent.userData.shape);
  return hit.find(s => !s.hollow) || hit[0] || null;
}
function onFloor(r, y) {       // content-local point where a world ray meets the height y
  const inv = content.matrixWorld.clone().invert(), o = r.origin.clone().applyMatrix4(inv), d = r.direction.clone().transformDirection(inv);
  const t = (y - o.y) / d.y; return d.y && t > 0 && t < 60 ? o.addScaledVector(d, t) : null;
}
const REACH = 1.2;             // dragging lifts things onto benches and shelves this much higher, not onto a container's roof
/** What a dragged object should stand on: the first flat top under your finger, or the floor. */
function standPoint(e, s, base, riders = []) {
  const r = fingerRay(e);
  for (const h of r.intersectObjects(shapes.filter(x => x !== s && !x.d.hidden && !riders.includes(x)).map(x => x.solid))) {
    const p = content.worldToLocal(h.point.clone());
    if (p.y > 0.02 && p.y <= base + REACH && Math.abs(h.face.normal.clone().transformDirection(h.object.matrixWorld).y) > 0.9) return p;
  }
  return onFloor(r.ray, 0);
}
const stage = $('stage');
stage.addEventListener('pointerdown', e => {
  if (!room) return;
  try { stage.setPointerCapture(e.pointerId); } catch {}
  pts.set(e.pointerId, { x: e.clientX, y: e.clientY });
  if (pts.size === 1) {
    tapAt = { x: e.clientX, y: e.clientY, t: performance.now() };
    drag = null;
    if (mode === 'pen') { tapAt = null; penStart(e); return; }
    if (mode === 'edit') {
      const s = sel;             // the selected object can be dragged even when something is in front of it
      if (s && !s.locked && fingerRay(e).intersectObject(s.solid).length) drag = { s, snap: snap(), moved: false, base: s.group.position.y - s.half, keepY: !!s.d.outline?.mount && s.d.outline.mount !== 'wallfloor' };
      if (drag) { drag.carry = carry(s); const at = drag.keepY ? onFloor(fingerRay(e).ray, s.group.position.y) : standPoint(e, s, drag.base, drag.carry.shapes); drag.off = at ? new V3(s.group.position.x - at.x, 0, s.group.position.z - at.z) : new V3(); if (drag.off.length() > 3) drag.off.set(0, 0, 0); }
    } else if (mode === 'moveroom') { const p = worldFloor(e); drag = p && { room: true, last: p }; }
  } else { tapAt = null; pinch = two(); if (stroke) penEnd(stroke.points.length < 6); if (drag && !drag.moved) drag = null; }
});
function two() { const [a, b] = [...pts.values()]; return { d: Math.hypot(a.x - b.x, a.y - b.y), a: Math.atan2(b.y - a.y, b.x - a.x), x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 }; }
function worldFloor(e) { const p = onFloor(fingerRay(e).ray, 0); return p && content.localToWorld(p); }
stage.addEventListener('pointermove', e => {
  const p = pts.get(e.pointerId); if (!p) return;
  const dx = e.clientX - p.x, dy = e.clientY - p.y; p.x = e.clientX; p.y = e.clientY;
  if (stroke) { if (pts.size === 1) for (const x of e.getCoalescedEvents?.().length ? e.getCoalescedEvents() : [e]) penTo(x); return; }
  if (tapAt && Math.hypot(p.x - tapAt.x, p.y - tapAt.y) > 10) tapAt = null;
  if (pts.size === 2 && pinch) {
    const n = two(); let da = n.a - pinch.a; da = Math.atan2(Math.sin(da), Math.cos(da));
    if (ar && mode === 'moveroom') turnRoom(-da);
    else if (ar && mode === 'edit' && sel && !sel.locked) { if (!pinch.on) { before(); pinch.on = carry(sel); } spin(sel, -da); pinch.on.store(); }
    else if (wide) { wide.lens.tan = THREE.MathUtils.clamp(wide.lens.tan * pinch.d / n.d, 0.3, 3); wide.tuned = true; resize(); }
    else if (!ar && orbit.inside) { orbit.fov = THREE.MathUtils.clamp(orbit.fov * pinch.d / n.d, 30, 125); resize(); }
    else if (!ar) {
      orbit.dist = THREE.MathUtils.clamp(orbit.dist * pinch.d / n.d, 0.5, 60);
      const k = orbit.dist / innerHeight * 1.2, f = new V3(Math.sin(orbit.yaw), 0, Math.cos(orbit.yaw)), r = new V3(f.z, 0, -f.x);
      orbit.c.addScaledVector(r, -(n.x - pinch.x) * k).addScaledVector(f, -(n.y - pinch.y) * k);
    }
    pinch = { ...n, on: pinch.on }; return;
  }
  if (tapAt || pts.size !== 1) return;
  if (drag?.s) {
    const s = drag.s, at = drag.keepY ? onFloor(fingerRay(e).ray, s.group.position.y) : standPoint(e, s, drag.base, drag.carry.shapes);
    if (!at) return;
    if (!drag.moved) { undoStack.push(drag.snap); drag.moved = true; }
    const g = v => Math.round(v * 100) / 100;         // 1 cm grid, like the headset
    s.group.position.set(g(at.x + drag.off.x), drag.keepY ? s.group.position.y : Math.max(0, at.y) + s.half, g(at.z + drag.off.z));
    drag.carry();
    if (s.tag) { s.tag.position.copy(s.group.position); s.tag.position.y += s.half + 0.12; }
  } else if (drag?.room) { const q = worldFloor(e); if (q) { content.position.x += q.x - drag.last.x; content.position.z += q.z - drag.last.z; content.updateMatrixWorld(true); drag.last = q; ar.rel = null; } }
  else if (wide) { const k = 2 * Math.atan(Math.tan(camera.fov * Math.PI / 360)) / innerHeight; wide.yaw += dx * k; wide.tilt = THREE.MathUtils.clamp(wide.tilt + dy * k, -0.5, 0.5); wide.tuned = true; }   // line it up by hand
  else if (!ar && orbit.inside) { orbit.look[0] += dx * 0.005; orbit.look[1] = THREE.MathUtils.clamp(orbit.look[1] + dy * 0.005, -1.5, 1.5); }
  else if (!ar) { orbit.yaw -= dx * 0.006; orbit.pitch = THREE.MathUtils.clamp(orbit.pitch + dy * 0.006, 0.05, 1.57); }
});
function lift(e) {
  if (!pts.delete(e.pointerId)) return;
  if (stroke) penEnd();
  if (pinch?.on) changed();
  if (pinch && wide?.tuned) keepLens();
  pinch = null;
  if (drag?.s && drag.moved) { drag.carry.store(); changed(); }
  drag = null;
  if (tapAt && pts.size === 0 && e.type === 'pointerup' && performance.now() - tapAt.t < 600) tap(e);
  tapAt = null;
}
stage.addEventListener('pointerup', lift); stage.addEventListener('pointercancel', lift);
$('ui').addEventListener('beforexrselect', e => e.preventDefault());
function turnRoom(a) { const c = aim ? content.localToWorld(aim.clone()) : content.position.clone(), q = new THREE.Quaternion().setFromAxisAngle(new V3(0, 1, 0), a); content.position.sub(c).applyQuaternion(q).add(c); content.quaternion.premultiply(q); content.updateMatrixWorld(true); ar.rel = null; }
const buzz = (ms = 15) => navigator.vibrate?.(ms);

// ================================================================ pen: doodle on the screen, it stays in the room
/** Where a finger draws: on a sheet of glass 1 m out from the camera. In the outside 3D views, level with the middle of the room. */
function penPoint(e) {
  const cam = eyeCam(), r = fingerRay(e).ray, f = new V3(0, 0, -1).transformDirection(cam.matrixWorld), out = ar || wide || orbit.inside ? PEN_OUT : orbit.dist;
  return content.worldToLocal(r.origin.clone().addScaledVector(r.direction, out / r.direction.dot(f)));
}
function penStart(e) { stroke = { color: penColor, width: 0.005, points: [], board: '' }; penTo(e); }
function penTo(e) {
  const p = penPoint(e), last = stroke.points.at(-1), gap = ar || wide || orbit.inside ? 0.004 : orbit.dist * 0.004;
  if (!last || p.distanceTo(new V3(...last)) >= gap) stroke.points.push(p.toArray());
}
function penEnd(drop) {
  const s = stroke; stroke = null; if (drop || !s.points.length) return;
  if (s.points.length === 1) s.points.push([s.points[0][0], s.points[0][1] + 0.004, s.points[0][2]]);   // a tap leaves a dot
  before(); room.drawings.push(s); changed();
}

function tap(e) {
  if (mode === 'edit') return select(pick(e));
  if (mode === 'place') return placeRoom();
  if (mode === 'box') {
    if (!aim) return toast('Aim the dot at the floor.');
    const s = C.snapCorner(corners, aim);
    buzz();
    if (s.close) return setMode('height', true);
    if (corners.some(c => c.distanceTo(s.p) < 0.02)) return;
    corners.push(s.p); dock(); return;
  }
  if (mode === 'height') { const h = boxHeight(); if (h) { buzz(30); boxSheet(C.makeBox(corners, h)); } return; }
  if (mode === 'tape') {
    if (!aim) return toast('Aim the dot at a surface.');
    buzz();
    if (!tapeStart) { tapeStart = aim.clone(); return; }
    const a = tapeStart, b = aim.clone(), dv = b.clone().sub(a); tapeStart = null;
    if (dv.length() < 0.005) return;
    before(); room.measurements.push({ name: `Tape ${room.measurements.length + 1}`, type: 'line', points: [a.toArray(), b.toArray()], distance_m: dv.length(), vertical_m: Math.abs(dv.y), horizontal_m: Math.hypot(dv.x, dv.z) }); changed();
  }
}

// ================================================================ modes, hints and the button row
const HINT = {
  place: () => (ar?.hit ? 'Tap to put the room here.' : 'Move the phone slowly and aim at clear floor.'),
  moveroom: () => 'Drag to slide the room. Twist two fingers to turn it.',
  box: () => corners.length === 0 ? 'Aim the dot at a bottom corner. Tap.' : corners.length < 3 ? 'Go round the object. Tap each corner.' : 'Tap the first corner again to close it.',
  height: () => 'Tilt up to the top edge. Tap to set the height.',
  tape: () => tapeStart ? 'Aim at the other end. Tap.' : 'Aim at one end. Tap.',
  pen: () => ar || wide ? 'Draw on the screen. It stays 1 m out from the phone.' : orbit.inside ? 'Draw on the screen. It stays 1 m out.' : 'Draw on the screen. It lands level with the middle of the room.',
  edit: () => room && !room.shapes.length ? 'This room is empty. Tap Add.' : wide && !sel ? (wide.sensor ? 'Stand still and look around. ' : '') + 'Lines off? Drag to line up, pinch to resize.' : '',
};
function setMode(m, keep) {
  mode = m; stroke = null; if (!keep) corners = []; tapeStart = null; wipe(draft);
  if (m !== 'edit' && sel) select(null);
  dock();
}
function dock() {
  const d = $('dock'); d.replaceChildren(); $('home').hidden = !!room; $('bar').hidden = d.hidden = $('hint').hidden = !room;
  if (!room) { $('chips').hidden = true; return; }
  $('title').textContent = room.name;
  const add = (...a) => d.append(btn(...a));
  const chips = $('chips'); chips.replaceChildren(); chips.hidden = true;
  if (mode === 'pen') { chips.hidden = false; for (const [k, c] of Object.entries(C.PEN)) { const b = el('button', { className: 'ink', ariaLabel: k, ariaPressed: String(k === penColor), onclick: () => { penColor = k; dock(); } }); b.style.setProperty('--ink-c', '#' + c.toString(16).padStart(6, '0')); chips.append(b); } }
  else if (!ar && !wide && !sel && mode === 'edit') { chips.hidden = false; for (const v of Object.keys(VIEWS)) { const b = btn(v, () => viewFrom(v)); b.ariaPressed = String(v === orbit.view); chips.append(b); } }
  if (sel) {
    if (!sel.locked) { add('↺ 15°', () => turnSel(15)); add('↻ 15°', () => turnSel(-15)); add('Up', () => liftSel(0.05)); add('Down', () => liftSel(-0.05)); }
    add('Copy', copySel);
    add('Save', () => saveCustom({ label: sel.d.name, type: sel.d.type, dims: sel.d.dims, outline: sel.d.outline }).then(() => toast('Saved to Custom objects.')));
    add('Delete', removeSel, 'bad'); add('Done', () => select(null), 'go');
  } else if (mode === 'place') add('Leave AR', endAR);
  else if (mode === 'edit') {
    if (wide) { add('Walk (AR)', wideToAR, 'go'); if (wide.lenses.length > 1) add('Next lens', nextLens); }
    else if (!ar) add('View in AR', () => startAR(), 'go');
    add('Add', addSheet); add('Pen', () => setMode('pen'));
    if (ar) { add('Wide', startWide); add('Box it', () => setMode('box')); add('Tape', () => setMode('tape')); add('Move room', () => setMode('moveroom')); add('Leave AR', endAR); }
    else if (wide) add('Leave', stopWide);
    else if (info.native) add('Send', sendRoom);
  } else {
    if (mode === 'pen' && room.drawings.length) add('Clear drawings', () => { before(); room.drawings = []; changed(); });
    if (mode === 'box' && corners.length >= 3) add('Close shape', () => setMode('height', true), 'go');
    add(mode === 'box' || mode === 'height' ? 'Cancel' : 'Done', () => setMode('edit'));
  }
}
let toastT = 0;
function toast(t) { const e = $('toast'); e.textContent = t; e.hidden = false; clearTimeout(toastT); toastT = setTimeout(() => { e.hidden = true; }, 3500); }
function sheet(title, ...kids) { $('panel').replaceChildren(el('h2', { textContent: title }), ...kids); $('sheet').hidden = false; }
function closeSheet() { $('sheet').hidden = true; document.activeElement?.blur?.(); }
$('sheet').onclick = e => { if (e.target === $('sheet')) closeSheet(); };
const row = (...b) => el('div', { className: 'row' }, ...b);
function field(name, value, props = {}) { const i = el('input', { value, ...props }); return [el('label', { textContent: name }, i), i]; }

// ================================================================ AR
async function startAR(resume) {
  if (!await navigator.xr?.isSessionSupported?.('immersive-ar').catch(() => false)) return toast("This phone's browser can't run AR. Use Chrome, and install Google Play Services for AR.");
  try {
    const session = await navigator.xr.requestSession('immersive-ar', { requiredFeatures: ['hit-test'], optionalFeatures: ['dom-overlay', 'anchors'], domOverlay: { root: $('ui') } });
    const a = { session, cam: new THREE.PerspectiveCamera(), hit: null, floor: null, anchor: null, rel: null, resume };
    session.addEventListener('end', () => {
      if (ar === a) ar = null;
      shapes.forEach(s => s.hides());
      $('dot').hidden = true; reticle.visible = false; floorGrid.visible = true; aim = null;
      content.position.set(0, 0, 0); content.quaternion.identity(); content.visible = true; content.updateMatrixWorld(true);
      setMode('edit'); resize(); saveRoom(); a.after?.();
    });
    await renderer.xr.setSession(session);
    const viewer = await session.requestReferenceSpace('viewer');
    a.source = await session.requestHitTestSource({ space: viewer });
    ar = a; shapes.forEach(s => s.hides()); floorGrid.visible = false; content.visible = false; $('dot').hidden = false;
    setMode('place');
  } catch (err) { stopSensor(); renderer.xr.getSession()?.end().catch(() => {}); toast(`AR didn't start: ${err.message}`); }
}

// ================================================================ wide camera
// Chrome's AR can't choose a lens, so this swaps AR for the phone's widest camera, seen from the spot where you stood.
// The motion sensors follow where you look. They can't follow walking: that's what AR is for.
const sensor = { q: null };
function onSensor(e) { if (e.beta !== null && e.beta !== undefined) sensor.q = C.phoneQuaternion(e.alpha || 0, e.beta, e.gamma || 0, screen.orientation?.angle || 0); }
function startSensor() { sensor.q = null; addEventListener('deviceorientation', onSensor); }
function stopSensor() { removeEventListener('deviceorientation', onSensor); sensor.q = null; }
const wait = ms => new Promise(r => setTimeout(r, ms));
async function startWide() {
  if (!navigator.mediaDevices?.getUserMedia) return toast("This browser can't open the camera.");
  const a = ar; if (!a || a.widening) return; a.widening = true; startSensor();
  for (let i = 0; i < 10 && !sensor.q; i++) await wait(50);
  if (ar !== a) return stopSensor();
  // Same moment, both ways of knowing where the phone points: the difference turns sensor readings into room directions.
  const m = content.matrixWorld.clone().invert().multiply(a.cam.matrixWorld), eye = new V3(), q = new THREE.Quaternion(); m.decompose(eye, q, new V3());
  const yaw = sensor.q ? C.yawOf(q.clone().multiply(sensor.q.clone().invert())) : 0;
  a.after = () => openWide({ eye, still: q, yaw, tilt: 0, sensor: !!sensor.q, lenses: [], lens: { tan: 1.2 }, stream: null });
  endAR();
}
async function getCam(video) {
  for (let i = 0; ; i++) {               // AR can take a moment to let go of the camera
    try { return await navigator.mediaDevices.getUserMedia({ audio: false, video: { width: { ideal: 1920 }, height: { ideal: 1440 }, ...video } }); }
    catch (e) { if (i > 5 || !['NotReadableError', 'AbortError'].includes(e.name)) throw e; await wait(350); }
  }
}
async function openWide(w) {
  wide = w; shapes.forEach(s => s.hides()); floorGrid.visible = false; $('cam').hidden = false; resize(); dock();
  try {
    w.stream = await getCam({ facingMode: 'environment' });     // asks permission; lens names are hidden until then
    if (wide !== w) return cut(w);
    w.tuning = await get('lenses') || {};
    w.lenses = C.rankLenses(await navigator.mediaDevices.enumerateDevices(), info.cams);
    const last = w.tuning.last; await useLens(w, w.lenses.find(l => l.key === last) || w.lenses[0]);
    if (wide === w && w.lens.tan < 0.8) toast(w.lenses.length > 1 ? 'Not wide enough? Tap Next lens.' : 'This phone only gives Chrome its normal lens, so this is as wide as it goes.');
  } catch (e) {
    cut(w); if (wide !== w) return;
    stopWide(); toast(e.name === 'NotAllowedError' ? 'Showcase needs the camera for this. Allow it in Chrome: the icon left of the address > Permissions.' : `The wide camera didn't open: ${e.message}`);
  }
}
function cut(w) { w.stream?.getTracks().forEach(t => t.stop()); w.stream = null; }
async function useLens(w, lens) {
  if (lens && w.stream?.getVideoTracks()[0].getSettings().deviceId !== lens.deviceId) { cut(w); w.stream = await getCam({ deviceId: { exact: lens.deviceId } }); }
  if (wide !== w) return cut(w);
  const t = w.stream.getVideoTracks()[0], z = t.getCapabilities?.().zoom;
  let tan = lens?.tan || 0.67;
  if (z?.min < 1) { await t.applyConstraints({ advanced: [{ zoom: z.min }] }).then(() => { tan /= z.min; }, () => {}); }   // some phones hide the ultrawide behind "0.5x"
  w.lens = { key: lens?.key || 'camera', deviceId: lens?.deviceId, tan: w.tuning[lens?.key] || tan }; w.tuned = false;
  const v = $('cam'); v.srcObject = w.stream; await v.play().catch(() => {}); resize(); dock();
}
async function nextLens() {
  const w = wide, i = w.lenses.findIndex(l => l.deviceId === w.lens.deviceId), l = w.lenses[(i + 1) % w.lenses.length]; if (w.busy) return; w.busy = true;
  try { await useLens(w, l); w.tuning.last = l.key; await put('lenses', w.tuning); toast(`Lens ${w.lenses.indexOf(l) + 1} of ${w.lenses.length}. Showcase remembers it.`); }
  catch (e) { toast(`That lens didn't open: ${e.message}`); await useLens(w, w.lenses[Math.max(0, i)]).catch(() => stopWide()); }
  w.busy = false;
}
function keepLens() { if (wide.lens.key) { wide.tuning ||= {}; wide.tuning[wide.lens.key] = wide.lens.tan; put('lenses', wide.tuning).catch(() => {}); } }
function wideQuat(w) {
  const q = w.sensor && sensor.q ? new THREE.Quaternion().setFromAxisAngle(new V3(0, 1, 0), w.yaw).multiply(sensor.q) : new THREE.Quaternion().setFromAxisAngle(new V3(0, 1, 0), w.yaw).multiply(w.still);
  return q.multiply(new THREE.Quaternion().setFromAxisAngle(new V3(1, 0, 0), w.tilt));
}
function stopWide(keepSensor) {
  const w = wide; if (!w) return; wide = null; cut(w); if (keepSensor !== true) stopSensor();
  $('cam').hidden = true; $('cam').srcObject = null; floorGrid.visible = true; shapes.forEach(s => s.hides()); setMode('edit'); resize();
}
/** Back to AR with the room still where it was, as long as you haven't walked off. */
async function wideToAR() { const w = wide; stopWide(true); await wait(300); await startAR(w); }
/** The whole picture is shown (not cropped), so the view is as wide as the lens. */
function wideFov() {
  const v = $('cam'), vw = v.videoWidth || 3, vh = v.videoHeight || 4, k = Math.min(innerWidth / vw, innerHeight / vh), f = Math.max(vw, vh) * k / 2 / wide.lens.tan;
  return 2 * Math.atan(innerHeight / 2 / f) * 180 / Math.PI;
}
$('cam').onresize = () => resize();
function endAR() { ar?.session.end().catch(() => {}); }
function placeRoom() {
  if (!ar?.hit) return toast('No floor found yet. Move the phone slowly over it.');
  const p = new V3().setFromMatrixPosition(ar.hit.m), f = new V3(0, 0, -1).transformDirection(ar.cam.matrixWorld);
  content.position.copy(p); content.rotation.set(0, Math.atan2(-f.x, -f.z), 0); content.visible = true; content.updateMatrixWorld(true);
  ar.floor = p.y; ar.rel = null; ar.anchor?.delete?.(); ar.anchor = null; ar.wantAnchor = true;
  buzz(30); setMode('edit');
}
function arFrame(frame) {
  const ref = renderer.xr.getReferenceSpace(), pose = frame.getViewerPose(ref);
  aim = null; reticle.visible = false; reticle.scale.setScalar(1);
  if (!pose) return;
  const view = pose.views[0], cam = ar.cam;
  cam.matrixWorld.fromArray(view.transform.matrix); cam.matrixWorldInverse.copy(cam.matrixWorld).invert();
  cam.projectionMatrix.fromArray(view.projectionMatrix); cam.projectionMatrixInverse.copy(cam.projectionMatrix).invert();
  if (ar.anchor && mode !== 'place') {
    const ap = frame.getPose(ar.anchor.anchorSpace, ref);
    if (ap) {
      const A = new THREE.Matrix4().fromArray(ap.transform.matrix);
      if (!ar.rel) { content.updateMatrix(); ar.rel = A.clone().invert().multiply(content.matrix); }
      else { const m = A.multiply(ar.rel), q = new THREE.Quaternion(), p = new V3(); m.decompose(p, q, new V3()); content.position.copy(p); content.rotation.set(0, new THREE.Euler().setFromQuaternion(q, 'YXZ').y, 0); content.updateMatrixWorld(true); }
    }
  }
  if (ar.resume && !pose.emulatedPosition) {       // coming back from the wide camera: you're on the same spot, so the room is too
    const w = ar.resume; ar.resume = null;
    const q = new THREE.Quaternion().setFromRotationMatrix(cam.matrixWorld).multiply(wideQuat(w).invert()); stopSensor();
    content.rotation.set(0, C.yawOf(q), 0); content.position.setFromMatrixPosition(cam.matrixWorld).sub(w.eye.clone().applyQuaternion(content.quaternion)); content.visible = true; content.updateMatrixWorld(true);
    ar.floor = content.position.y; ar.rel = null; ar.settle = ar.wantAnchor = true; setMode('edit');
  }
  ar.hit = null; let any = null;
  for (const r of frame.getHitTestResults(ar.source)) {
    const hp = r.getPose(ref); if (!hp) continue;
    const m = new THREE.Matrix4().fromArray(hp.transform.matrix); any ||= m;
    if (new V3().setFromMatrixColumn(m, 1).normalize().y > 0.85) { ar.hit = { m, r }; break; }
  }
  if (ar.settle && ar.hit) {             // then sit it exactly on the real floor, unless that's a bench or a table
    const y = new V3().setFromMatrixPosition(ar.hit.m).y;
    if (Math.abs(y - content.position.y) < 0.2) { content.position.y = y; content.updateMatrixWorld(true); ar.floor = y; ar.rel = null; ar.settle = false; }
  }
  if (ar.wantAnchor && ar.hit) {         // keeps the room put as tracking improves; can only be made inside a frame
    ar.wantAnchor = false; const a = ar;
    try { a.hit.r.createAnchor?.().then(x => { if (ar === a) { a.anchor = x; a.rel = null; } else x.delete(); }).catch(() => {}); } catch {}
  }
  const center = { origin: new V3().setFromMatrixPosition(cam.matrixWorld), direction: new V3(0, 0, -1).transformDirection(cam.matrixWorld) };
  if (mode === 'place') { if (ar.hit) { reticle.visible = true; reticle.position.setFromMatrixPosition(ar.hit.m); } return; }
  if (mode === 'tape') {                 // the nearer of: a real surface, an object in the room
    ray.set(center.origin, center.direction);
    const v = ray.intersectObjects(shapes.filter(s => !s.d.hidden).map(s => s.solid))[0], w = any && new V3().setFromMatrixPosition(any);
    const p = v && (!w || v.distance < w.distanceTo(center.origin)) ? v.point : w;
    aim = p ? content.worldToLocal(p.clone()) : onFloor(center, 0);
  } else aim = onFloor(center, 0);       // the dot is locked to the floor, whatever is standing in front of it
  if (aim && mode !== 'height') { reticle.visible = true; reticle.position.copy(content.localToWorld(aim.clone())); }
}

// ================================================================ Box it
function boxHeight() { const inv = content.matrixWorld.clone().invert(); return C.heightFromRay(corners, new V3().setFromMatrixPosition(ar.cam.matrixWorld).applyMatrix4(inv), new V3(0, 0, -1).transformDirection(ar.cam.matrixWorld).transformDirection(inv)); }
let tagS = null;
function drawDraft() {
  if (tagS) draft.remove(tagS);   // kept, not thrown away
  wipe(draft);
  if (stroke?.points.length > 1) { const v = []; for (let i = 0; i + 1 < stroke.points.length; i++) v.push(...stroke.points[i], ...stroke.points[i + 1]); draft.add(lines(v, C.PEN[stroke.color], 5)); }
  if (mode === 'tape' && tapeStart && aim) { draft.add(lines([...tapeStart.toArray(), ...aim.toArray()], 0xffe14d, 4)); tag(C.fmt(tapeStart.distanceTo(aim), room.units), tapeStart.clone().lerp(aim, 0.5)); }
  if (mode !== 'box' && mode !== 'height') return;
  const v = [], n = corners.length, edge = (a, b) => v.push(...a.toArray(), ...b.toArray());
  for (const c of corners) for (const [dx, dz] of [[0.03, 0], [0, 0.03]]) v.push(c.x - dx, c.y, c.z - dz, c.x + dx, c.y, c.z + dz);
  for (let i = 0; i + 1 < n; i++) edge(corners[i], corners[i + 1]);
  if (mode === 'box' && n && aim) { const s = C.snapCorner(corners, aim); edge(corners[n - 1], s.p); if (s.close) reticle.scale.setScalar(2); if (corners[n - 1].distanceTo(s.p) > 0.02) tag(C.fmt(corners[n - 1].distanceTo(s.p), room.units), corners[n - 1].clone().lerp(s.p, 0.5)); }
  if (mode === 'height') {
    const h = boxHeight() || 0.01, up = new V3(0, h, 0);
    edge(corners[n - 1], corners[0]);
    corners.forEach((c, i) => { const t = c.clone().add(up); edge(c, t); edge(t, corners[(i + 1) % n].clone().add(up)); });
    tag(`${C.fmt(h, room.units)} high`, corners.reduce((s, c) => s.add(c), new V3()).divideScalar(n).add(up));
  }
  if (v.length) draft.add(lines(v, 0xffe14d, 4));
}
function tag(t, p) {          // redrawn only when the text changes
  if (tagS?.userData.text !== t) { tagS?.material.map.dispose(); tagS?.material.dispose(); tagS = label(t); tagS.userData.text = t; }
  tagS.position.copy(p); tagS.position.y += 0.06; draft.add(tagS);
}

function boxSheet(b) {
  if (!b) { toast('That outline is too small. Try again.'); return setMode('box'); }
  const mm = v => Math.round(v * 1000), [nl, name] = field('Name', C.copyName('Phone box', customs.map(c => c.label)), { maxLength: 60 });
  const [a, x] = field('Length mm', mm(b.dims.x), { type: 'number', inputMode: 'numeric', min: 10 }), [c, z] = field('Width mm', mm(b.dims.z), { type: 'number', inputMode: 'numeric', min: 10 }), [d, y] = field('Height mm', mm(b.dims.y), { type: 'number', inputMode: 'numeric', min: 10 });
  const done = async (send) => {
    const dims = { x: +x.value / 1000, y: +y.value / 1000, z: +z.value / 1000 };
    if (!C.goodDims('box', dims)) return toast('Each size needs a number above 0.');
    const base = b.position[1] - b.dims.y / 2, item = { label: name.value.trim() || 'Phone box', type: 'box', dims, outline: b.outline };
    const saved = await saveCustom(item);
    addShape({ ...item, position: [b.position[0], base + dims.y / 2, b.position[2]], quaternion: b.quaternion });
    closeSheet(); mode = 'edit'; corners = []; wipe(draft); dock();
    if (send) sendCustoms([saved]); else toast('Saved to Custom objects.');
  };
  sheet('Save this box', nl, el('div', { className: 'three' }, a, c, d), el('p', { className: 'empty', textContent: 'Phone AR can be a few cm out. Type in tape-measured sizes if they matter.' }),
    row(btn('Save', () => done(false), lan.ok ? '' : 'go'), ...(lan.ok ? [btn('Save and send', () => done(true), 'go')] : [])), row(btn('Draw it again', () => { closeSheet(); setMode('box'); }, 'quiet')));
}
async function saveCustom(it) { const c = { uid: crypto.randomUUID(), label: C.copyName(it.label, customs.map(x => x.label)), type: it.type, dims: { ...it.dims }, outline: structuredClone(it.outline || {}), sent: false }; customs.unshift(c); await put('customs', customs); home(); return c; }

// ================================================================ Add
function addSheet() {
  const cats = ['Custom', ...new Set(palette.map(p => p.cat))], q = el('input', { type: 'search', placeholder: 'Search objects', ariaLabel: 'Search objects' });
  const pickCat = el('select', { ariaLabel: 'Category' }, ...['All', ...cats].map(c => el('option', { value: c, textContent: c }))), list = el('div');
  const draw = () => {
    const all = [...customs.map(c => ({ ...c, cat: 'Custom' })), ...palette], t = q.value.trim().toLowerCase();
    const hit = all.filter(p => (pickCat.value === 'All' || p.cat === pickCat.value) && p.label.toLowerCase().includes(t));
    list.replaceChildren(...hit.map(p => { const b = btn(p.label, () => { closeSheet(); addShape(p, ar ? null : wide ? onFloor({ origin: camera.position.clone(), direction: new V3(0, 0, -1).transformDirection(camera.matrixWorld) }, 0) : orbit.inside ? roomPoints().b.getCenter(new V3()).setY(0) : orbit.c.clone().setY(0)); }); b.append(el('small', { textContent: C.fmtDims(p.type, p.dims, room.units) })); return el('div', { className: 'item' }, b); }));
    if (!hit.length) list.append(el('p', { className: 'empty', textContent: pickCat.value === 'Custom' && !t ? 'No custom objects yet. In AR, tap Box it to make one.' : 'Nothing matches.' }));
  };
  q.oninput = pickCat.onchange = draw; draw();
  sheet('Add an object', el('div', { className: 'three', style: 'grid-template-columns:1fr 1fr;margin-bottom:8px' }, q, pickCat), list);
}

// ================================================================ headset link (the Android app does the Wi-Fi part)
const lan = { ok: false, ip: '', code: '', seq: 0, busy: false, fails: 0, state: 'off', name: '' };
const api = (path, opt = {}) => fetch(path, { ...opt, headers: { 'X-Showcase': '1', ...opt.headers } });
async function hs(path, body) {
  const r = await api(`/lan/req?ip=${encodeURIComponent(lan.ip)}&path=${encodeURIComponent(path)}`, { method: body === undefined ? 'GET' : 'POST', headers: { 'X-Framespace-Code': lan.code }, body: body === undefined ? undefined : JSON.stringify(body), signal: AbortSignal.timeout(20000) });
  const d = await r.json().catch(() => ({}));
  if (!r.ok) throw Object.assign(new Error(d.error || 'The headset sent an error.'), { status: r.status });
  return d;
}
const saveLan = () => put('lan', { ip: lan.ip, code: lan.code, seq: lan.seq });
async function connect(ip, code) { Object.assign(lan, { ip, code }); const d = await hs('/fs/rooms'); Object.assign(lan, { ok: true, fails: 0, rooms: d.rooms, seq: d.drop.seq }); await saveLan(); home(); if (d.drop.seq > 0) await pull(d.drop.id, true); else toast('Connected to the headset.'); }
async function findHeadset() {
  lan.state = 'scan'; home();
  let found = [];
  try { found = (await (await api('/lan/scan')).json()).headsets || []; } catch {}
  lan.state = 'off'; home();
  const [il, ip] = field(found.length ? 'Headset address' : 'Address shown in the headset', found[0]?.ip || lan.ip, { inputMode: 'decimal', placeholder: '192.168.1.20' }), [cl, code] = field('6-digit code', '', { inputMode: 'numeric', maxLength: 7, autocomplete: 'off' });
  const go = btn('Connect', async () => {
    go.disabled = true;
    try { await connect(ip.value.trim(), code.value.replace(/\s/g, '')); closeSheet(); } catch (e) { toast(e.message); } go.disabled = false;
  }, 'go');
  sheet(found.length ? 'Headset found' : 'No headset found yet', el('p', { textContent: 'In Framespace on the headset: left ≡ button > Share to phone > turn Sharing on. Then type the code it shows.' + (found.length ? '' : ' The phone and headset must be on the same Wi-Fi.') }), il, cl, row(go), row(btn('Search again', () => { closeSheet(); findHeadset(); }, 'quiet')));
}
async function poll() {
  if (!info.native || !lan.ip || !lan.code || lan.busy || document.hidden) return;
  lan.busy = true;
  try {
    const d = await hs('/fs/rooms'), was = lan.ok; lan.ok = true; lan.fails = 0;
    const changedList = JSON.stringify(d.rooms) !== JSON.stringify(lan.rooms); lan.rooms = d.rooms;
    if (d.drop.seq > lan.seq) { lan.seq = d.drop.seq; await saveLan(); await pull(d.drop.id, !ar && !wide && $('sheet').hidden); }
    if (!was || changedList) home();
  } catch (e) {
    if (e.status === 401) { lan.ok = false; lan.code = ''; await saveLan(); home(); toast('The headset has a new code. Connect again.'); }
    else if (++lan.fails >= 2 && lan.ok) { lan.ok = false; home(); }
  }
  lan.busy = false;
}
async function pull(id, open) {
  const r = C.readRoom(await hs('/fs/room?id=' + encodeURIComponent(id)));
  if (!r) return toast("That room couldn't be read.");
  await keep(r); toast(`${r.name} is on your phone.`); if (open) await openRoom(r.id);
}
/** Store an incoming room. If you changed the phone's copy, that copy is kept under another name. */
async function keep(r) {
  if (room?.id === r.id) await saveRoom();
  const old = await get('room:' + r.id);
  if (old?.edited) { const id = crypto.randomUUID(); await put('room:' + id, { ...old, id, name: old.name.replace(/ \(phone edits\)$/, '') + ' (phone edits)' }); if (room?.id === r.id) { room.id = id; room.name = (await get('room:' + id)).name; dock(); } }
  if (room?.id === r.id) { room = r; undoStack = []; showRoom(); }
  r.edited = false; r.phone_updated = new Date().toISOString(); await put('room:' + r.id, r); home();
}
async function sendRoom() {
  if (!lan.ok) return toast('Connect to the headset first, on the Rooms page.');
  await saveRoom(); const { edited, phone_updated, ...r } = room;
  try { const a = await hs('/fs/room', r); toast(`Sent. It's "${a.name}" in the headset's Rooms.`); } catch (e) { toast(`Not sent: ${e.message}`); }
}
async function sendCustoms(list) {
  if (!lan.ok) return toast('Connect to the headset first.');
  try { const a = await hs('/fs/custom', list.map(({ sent, ...c }) => c)); if (a.bad) return toast(`The headset refused ${a.bad} of them.`); list.forEach(c => { c.sent = true; }); await put('customs', customs); home(); toast(list.length === 1 ? `${list[0].label} is in the headset's Custom tab.` : `${list.length} objects are in the headset's Custom tab.`); } catch (e) { toast(`Not sent: ${e.message}`); }
}

// ================================================================ home page
let homeN = 0;
async function home() {
  const n = ++homeN, keys = (await store('readonly', s => s.getAllKeys())).filter(k => String(k).startsWith('room:')), all = await Promise.all(keys.map(get));
  if (n !== homeN) return;
  const link = $('link'); link.replaceChildren();
  if (!info.native) link.append(el('p', { textContent: 'In a browser you can open room files. To get rooms straight from the headset, use the Android app.' }));
  else if (lan.state === 'scan') link.append(el('p', { textContent: 'Looking for your headset…' }));
  else if (lan.ok) {
    link.append(el('p', { textContent: 'Connected to your headset. Use Send this room in the headset, or pick one here.' }), btn('Get a room', () => sheet('Rooms on the headset', ...(lan.rooms || []).map(r => { const b = btn(r.name, async () => { closeSheet(); try { await pull(r.id, true); } catch (e) { toast(e.message); } }); b.append(el('small', { textContent: `${r.count} objects · ${r.updated}` })); return el('div', { className: 'item' }, b); })), 'go'));
  } else link.append(el('p', { textContent: lan.code ? 'Headset not found. Open Framespace there with Sharing on, on the same Wi-Fi.' : 'Link your headset once. After that, rooms you send open here by themselves.' }), btn('Connect headset', findHeadset, 'go'));
  all.sort((a, b) => String(b.phone_updated || '').localeCompare(String(a.phone_updated || '')));
  $('rooms').replaceChildren(...all.map(r => { const b = btn(r.name, () => openRoom(r.id)); b.append(el('small', { textContent: `${r.shapes.length} object${r.shapes.length === 1 ? '' : 's'}${r.edited ? ' · changed on this phone' : ''}` })); return el('div', { className: 'item' }, b, btn('More', () => roomSheet(r), 'quiet')); }));
  if (!all.length) $('rooms').append(el('p', { className: 'empty', textContent: 'No rooms on this phone yet.' }));
  const un = customs.filter(c => !c.sent);
  $('customs').replaceChildren(...customs.map(c => { const b = btn(c.label, () => customSheet(c)); b.append(el('small', { textContent: `${C.fmtDims(c.type, c.dims)}${c.sent ? ' · on the headset' : ''}` })); return el('div', { className: 'item' }, b); }), ...(customs.length ? [] : [el('p', { className: 'empty', textContent: 'Open a room in AR and tap Box it to make one.' })]), ...(un.length && lan.ok ? [row(btn(`Send ${un.length} new to the headset`, () => sendCustoms(un), 'go'))] : []));
}
async function openRoom(id) {
  if (room) await saveRoom();
  if (wide) stopWide();
  if (ar) { const s = ar.session; await new Promise(ok => { s.addEventListener('end', ok, { once: true }); endAR(); }); }
  const r = await get('room:' + id); if (!r) return; room = r; undoStack = []; mode = 'edit'; corners = []; showRoom(); viewFrom('Whole room');
}
$('back').onclick = async () => { if (wide) return stopWide(); if (ar) return endAR(); await saveRoom(); room = null; undoStack = []; showRoom(); home(); };
$('title').onclick = () => { if (room && !ar && !wide) roomSheet(room); };
function roomSheet(r) {
  const [l, i] = field('Room name', r.name, { maxLength: 60 });
  sheet('Room', l, row(btn('Save name', async () => { r.name = i.value.trim() || r.name; r.edited = true; if (room?.id === r.id) room.name = r.name; await put('room:' + r.id, r); closeSheet(); dock(); home(); }, 'go')), row(btn('Save as a file', () => download(r)), btn('Delete', () => sheet(`Delete ${r.name}?`, el('p', { textContent: 'This removes it from this phone only. It can\'t be undone.' }), row(btn('Keep it', closeSheet), btn('Delete', async () => { clearTimeout(saveT); if (room?.id === r.id) { room = null; showRoom(); } await del('room:' + r.id); closeSheet(); home(); }, 'bad'))), 'bad')));
}
function customSheet(c) {
  const [l, i] = field('Name', c.label, { maxLength: 60 });
  sheet('Custom object', el('p', { className: 'empty', textContent: C.fmtDims(c.type, c.dims) }), l, row(btn('Save name', async () => { c.label = i.value.trim() || c.label; await put('customs', customs); closeSheet(); home(); }, 'go'), ...(lan.ok && !c.sent ? [btn('Send to headset', () => { closeSheet(); sendCustoms([c]); })] : [])), row(btn('Delete from this phone', async () => { customs = customs.filter(x => x !== c); await put('customs', customs); closeSheet(); home(); }, 'bad')));
}
function download(r) { const { edited, phone_updated, ...d } = r, a = el('a', { href: URL.createObjectURL(new Blob([JSON.stringify(d, null, 2)], { type: 'application/json' })), download: `framespace-${r.name.replace(/[^\p{L}\p{N}]+/gu, '-').toLowerCase()}.json` }); a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 10000); closeSheet(); }
$('newroom').onclick = async () => { const n = (await store('readonly', s => s.getAllKeys())).filter(k => String(k).startsWith('room:')).length + 1, r = C.readRoom({ app: 'Framespace', id: crypto.randomUUID(), name: `Phone room ${n}`, units: 'metric', shapes: [], measurements: [], drawings: [] }); r.edited = true; r.phone_updated = new Date().toISOString(); await put('room:' + r.id, r); openRoom(r.id); };
$('import').onclick = () => $('file').click();
$('file').onchange = async e => { const f = e.target.files[0]; e.target.value = ''; if (!f) return; let r = null; try { r = C.readRoom(JSON.parse(await f.text())); } catch {} if (!r) return toast("That isn't a Framespace room file."); await keep(r); openRoom(r.id); };

// ================================================================ frames
function resize() { if (renderer.xr.isPresenting) return; renderer.setSize(innerWidth, innerHeight, false); camera.aspect = innerWidth / innerHeight; camera.fov = wide ? wideFov() : orbit.fov; camera.updateProjectionMatrix(); }
addEventListener('resize', resize);
let lastHint = null;
renderer.setAnimationLoop((t, frame) => {
  if (!room) { if (!renderer.xr.isPresenting) return; }
  if (ar && frame) arFrame(frame);
  if (wide) { camera.position.copy(wide.eye); camera.quaternion.copy(wideQuat(wide)); camera.updateMatrixWorld(); } else if (!ar) aimCamera();
  if (room) {
    const boxing = mode === 'box' || mode === 'height';        // the room's lines would only be in the way
    marks.visible = !boxing; for (const s of shapes) s.group.visible = !s.d.hidden && !boxing;
    drawDraft();
  }
  const eye = new V3().setFromMatrixPosition(eyeCam().matrixWorld), w = new V3();
  for (const g of [marks, draft]) for (const s of g.children) if (s.isSprite) { const k = Math.max(0.2, s.getWorldPosition(w).distanceTo(eye)) * 0.9; s.scale.set(s.userData.w * k, s.userData.h * k, 1); }
  const h = room ? HINT[mode]() : ''; if (h !== lastHint) $('hint').textContent = lastHint = h;
  renderer.render(scene, camera);
});

(async () => {
  resize();
  palette = C.parseObjects(await (await fetch('./objects.csv')).text());
  customs = await get('customs') || []; Object.assign(lan, await get('lan') || {});
  try { const r = await api('/app/info'); if (r.ok) info = await r.json(); } catch {}
  if (!info.version) info = { version: (await (await fetch('./VERSION')).text()).trim(), native: false };
  $('ver').textContent = `Showcase ${info.version}`;
  dock(); await home();
  if (info.native) { poll(); setInterval(poll, 3000); }
  document.documentElement.dataset.ready = '1';
})();
window.__showcase = { THREE, C, renderer, get room() { return room; }, get shapes() { return shapes; }, get mode() { return mode; }, get ar() { return ar; }, get customs() { return customs; }, get sel() { return sel; }, get aim() { return aim; }, get corners() { return corners; }, content, camera, lan, orbit, select, get wide() { return wide; }, get stroke() { return stroke; }, viewFrom, carry, addShape, marks };
