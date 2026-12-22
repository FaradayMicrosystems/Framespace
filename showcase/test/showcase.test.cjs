// Showcase end to end: the real headset app (headless) + the phone's Wi-Fi server + the app in an emulated phone browser.
// Run: showcase/build.sh && node showcase/test/showcase.test.cjs      (GODOT=path to Godot 4.6.2; without it the link part is skipped)
const { chromium } = require('playwright'), { spawn, execFileSync } = require('child_process'), fs = require('fs'), path = require('path'), os = require('os');
const ROOT = path.join(__dirname, '..', '..'), WWW = path.join(__dirname, '..', 'build', 'www'), URL0 = 'http://localhost:47800/', shots = path.join(ROOT, 'test-results');
fs.mkdirSync(shots, { recursive: true });
let last, bad = 0, n = 0; const check = (name, ok, i = '') => { n++; if (!ok) bad++; console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${i !== '' ? '  -- ' + i : ''}`); };
const procs = [], sleep = ms => new Promise(r => setTimeout(r, ms));
const run = (cmd, args, ready, opt) => new Promise((ok, no) => { const p = spawn(cmd, args, opt); procs.push(p); let o = ''; const f = b => { o += b; if (o.includes(ready)) ok(p); }; p.stdout.on('data', f); p.stderr.on('data', f); p.on('exit', () => no(new Error(cmd + ' stopped: ' + o.slice(-800)))); setTimeout(() => no(new Error(cmd + ' slow: ' + o.slice(-800))), 60000); });
(async () => {
  const cls = fs.mkdtempSync(path.join(os.tmpdir(), 'fs-')), home = fs.mkdtempSync(path.join(os.tmpdir(), 'fsh-'));
  execFileSync('javac', ['-d', cls, path.join(__dirname, '..', 'server', 'Server.java')], { stdio: 'ignore' });
  await run('java', ['-cp', cls, 'com.faradaymicrosystems.showcase.Server', WWW, '9.9'], 'ready');
  const ip = Object.values(os.networkInterfaces()).flat().find(a => a.family === 'IPv4' && !a.internal && /^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(a.address))?.address;
  const link = !!process.env.GODOT && !!ip;
  if (link) await run(process.env.GODOT, ['--headless', '--path', path.join(ROOT, 'native'), '-s', path.join(__dirname, 'headset.gd')], 'HEADSET READY', { env: { ...process.env, XDG_DATA_HOME: home } });
  else console.log('SKIP  headset link (no GODOT or no private address)');
  const pressSend = () => fs.writeFileSync(path.join(home, 'godot/app_userdata/Framespace/send'), '1');

  // The phone's server only answers our own page.
  const code = async (p, h) => (await fetch(URL0 + p, { headers: h })).status;
  check('Other websites are refused', await code('app/info', {}) === 403 && await code('app/info', { 'x-showcase': '1' }) === 200);
  check('Only home network addresses can be reached', await code('lan/req?ip=8.8.8.8&path=/fs/rooms', { 'x-showcase': '1' }) === 400);
  check('No files outside the app', await code('..%2f..%2fVERSION') === 404);

  const browser = await chromium.launch({ ...(process.env.PW_CHROMIUM ? { executablePath: process.env.PW_CHROMIUM } : {}), args: ['--use-fake-device-for-media-stream', '--use-fake-ui-for-media-stream', '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const ctx = await browser.newContext({ viewport: { width: 400, height: 820 }, hasTouch: true, isMobile: true, acceptDownloads: true }), page = await ctx.newPage(), errors = [];
  page.on('pageerror', e => errors.push(e.stack)); page.on('console', m => { if (m.type() === 'error' && !/Failed to load resource/.test(m.text())) errors.push(m.text()); });
  await page.route('**/vendor/iwer.module.js', r => r.fulfill({ path: path.join(ROOT, 'vendor/iwer.module.js'), contentType: 'text/javascript' }));
  await page.route('**/phone-ar.js', r => r.fulfill({ path: path.join(__dirname, 'phone-ar.js'), contentType: 'text/javascript' }));
  await page.route(URL0, async r => { const b = fs.readFileSync(path.join(WWW, 'index.html'), 'utf8').replace('<script type="module" src="app.js">', '<script type="module" src="phone-ar.js"></script><script type="module" src="app.js">'); r.fulfill({ body: b, contentType: 'text/html' }); });
  const open = async () => { await page.goto(URL0); await page.waitForFunction(() => document.documentElement.dataset.ready === '1', null, { timeout: 20000 }); };
  const S = (f, a) => page.evaluate(f, a), b = t => page.getByRole('button', { name: t, exact: true }), shot = f => page.screenshot({ path: path.join(shots, 'showcase-' + f + '.png') });
  const toast = t => page.waitForFunction(t => document.getElementById('toast').textContent.includes(t), t, { timeout: 15000 }).then(() => true, () => false);
  last = () => S(() => document.getElementById('toast').textContent).catch(() => '').then(t => `toast: ${t} errors: ${errors.join(' | ')}`).then(async t => { await shot('stopped').catch(() => {}); return t + ' ' + await S(() => { const w = window.__showcase; return JSON.stringify({ hit: !!w.ar?.hit, aim: w.aim, cam: w.ar?.cam.matrixWorld.elements.slice(8, 15), own: w.ar && Object.getPrototypeOf(w.ar.session).constructor.name, at: document.elementFromPoint(200, 380)?.outerHTML.slice(0, 200) }); }); });
  await open();
  check('Home page opens', await page.getByText('No rooms on this phone yet.').isVisible());
  await shot('home');

  if (link) {
    const scan = await S(() => fetch('/lan/scan', { headers: { 'X-Showcase': '1' } }).then(r => r.json()));
    check('Search finds the headset', scan.headsets.some(h => h.ip === ip && h.hello.version), JSON.stringify(scan));
    await b('Connect headset').click(); await page.getByLabel('6-digit code').waitFor({ timeout: 20000 });
    await page.getByLabel(/address/i).fill(ip); await page.getByLabel('6-digit code').fill('111111'); await b('Connect').click();
    check('A wrong code is refused', await toast('Wrong code'));
    await shot('connect');
    await page.getByLabel('6-digit code').fill('123 456'); await b('Connect').click();
    check('The right code connects', await toast('Connected'));
    pressSend();
    await page.waitForFunction(() => window.__showcase.room, null, { timeout: 15000 });
    check('"Send this room" on the headset opens it on the phone by itself', await S(() => window.__showcase.shapes.length) === 3);
    await sleep(600); await shot('room3d');
    const c20 = await S(() => window.__showcase.shapes[0].d.dims);
    check('Sizes arrive true (20ft container 6.058 m)', Math.abs(c20.x - 6.058) < 1e-6, c20.x);
  } else { await b('New room').click(); await page.waitForFunction(() => window.__showcase.room); }
  const base = await S(() => window.__showcase.shapes.length);

  // Add something small, drag it, undo.
  await b('Add').click(); await page.getByLabel('Search objects').fill('pallet'); await shot('add');
  await page.locator('#panel .item button').first().click();
  check('Add puts an object in the room, standing on the floor', await S(() => { const s = window.__showcase.sel; return s && Math.abs(s.group.position.y - s.half) < 1e-6; }));
  const scr = () => S(() => { const s = window.__showcase.sel, v = s.group.position.clone().project(window.__showcase.camera); return { x: (v.x + 1) / 2 * innerWidth, y: (1 - v.y) / 2 * innerHeight, p: s.group.position.toArray(), half: s.half }; });
  if (link) await S(() => { const w = window.__showcase; w.orbit.c.copy(w.sel.group.position); w.orbit.dist = 4; w.orbit.pitch = 1.3; w.content.children.forEach(() => {}); });
  await sleep(300);
  const p0 = await scr(); await page.mouse.move(p0.x, p0.y); await page.mouse.down(); for (let i = 1; i <= 8; i++) await page.mouse.move(p0.x + i * 4, p0.y + i * 4); await page.mouse.up();
  const p1 = await scr();
  check('Drag moves it along the floor', Math.hypot(p1.p[0] - p0.p[0], p1.p[2] - p0.p[2]) > 0.05, p0.p + ' -> ' + p1.p);
  await b('Undo').click(); const p2 = await scr();
  check('Undo puts it back', Math.hypot(p2.p[0] - p0.p[0], p2.p[2] - p0.p[2]) < 1e-6);
  await b('Done').click();

  // Stacks: pallet > carton > carton, a pinned one, and one standing beside it.
  const stack = await S(() => { const w = window.__showcase, box = (label, x, y, z, p, o) => w.addShape({ label, type: 'box', dims: { x, y, z }, outline: {}, position: p, quaternion: [0, 0, 0, 1], ...o }, null, true);
    window.__st = [box('Base', 1, 0.2, 1, [20, 0.1, 0]), box('Mid', 0.4, 0.4, 0.4, [20.3, 0.4, 0]), box('Top', 0.2, 0.2, 0.2, [20.3, 0.7, 0.1]), box('Hang', 1, 0.1, 0.2, [19.2, 0.25, 0.4]), box('Beside', 0.4, 0.4, 0.4, [21, 0.2, 0]), box('Nail', 0.1, 0.1, 0.1, [19.9, 0.25, -0.4])];
    window.__st[5].d.pinned = true; w.select(window.__st[0]); return w.carry(window.__st[0]).shapes.map(s => s.d.name).sort().join(); });
  check('What rides: the whole stack and what hangs over the edge, not the pinned one or the one beside it', stack === 'Hang,Mid,Top', stack);
  const at = () => S(() => window.__st.map(s => s.group.position.toArray()));
  await S(() => { const w = window.__showcase; w.viewFrom('Top'); w.orbit.c.set(20, 0, 0); w.orbit.dist = 5; w.orbit.pitch = 1.3; }); await sleep(250);
  const s0 = await at(), g = await S(() => { const w = window.__showcase, v = w.sel.group.position.clone().add(new w.THREE.Vector3(-0.2, 0.1, 0.1)).project(w.camera); return { x: (v.x + 1) / 2 * innerWidth, y: (1 - v.y) / 2 * innerHeight }; });
  await page.mouse.move(g.x, g.y); await page.mouse.down(); for (let i = 1; i <= 10; i++) await page.mouse.move(g.x + i * 5, g.y + i * 6); await page.mouse.up();
  const s1 = await at(), mv = s1.map((p, i) => p.map((v, k) => v - s0[i][k])), same = (a, b) => a.every((v, i) => Math.abs(v - b[i]) < 1e-6);
  check('Dragging the bottom one moves the stack with it, still stacked', Math.hypot(mv[0][0], mv[0][2]) > 0.1 && Math.abs(mv[0][1]) < 1e-6 && [1, 2, 3].every(i => same(mv[i], mv[0])) && same(mv[4], [0, 0, 0]) && same(mv[5], [0, 0, 0]), JSON.stringify(mv[0]));
  check('The stack is saved where you left it', await S(() => window.__st.every(s => s.group.position.toArray().every((v, i) => v === s.d.position[i]))));
  await shot('stack');
  await b('Up').click(); const s2 = await at(); check('Up lifts the stack', Math.abs(s2[2][1] - s1[2][1] - 0.05) < 1e-6 && Math.abs(s2[0][1] - s1[0][1] - 0.05) < 1e-6);
  for (let i = 0; i < 6; i++) await b('↺ 15°').click();
  const s3 = await at(), rel = p => [p[1][0] - p[0][0], p[1][2] - p[0][2]];
  check('Turning 90° swings the stack round with it', Math.abs(rel(s3)[0] - rel(s2)[1]) < 1e-6 && Math.abs(rel(s3)[1] + rel(s2)[0]) < 1e-6, rel(s2) + ' -> ' + rel(s3));
  const n0 = await S(() => window.__showcase.shapes.length); await b('Copy').click();
  check('Copy copies the stack', await S(() => window.__showcase.shapes.length) === n0 + 4);
  await b('Undo').click(); check('One Undo takes the copied stack away', await S(() => window.__showcase.shapes.length) === n0);
  for (let i = 0; i < 8; i++) await b('Undo').click();         // the drag, Up and six turns; the pallet stays
  await S(() => { const w = window.__showcase; for (const n of ['Base', 'Mid', 'Top', 'Hang', 'Beside', 'Nail']) { const s = w.shapes.find(s => s.d.name === n); if (s) { w.room.shapes.splice(w.room.shapes.indexOf(s.d), 1); w.shapes.splice(w.shapes.indexOf(s), 1); s.free(); } } w.select(null); });

  // Camera angles.
  await S(async () => { const w = window.__showcase, l = w.C.parseObjects(await (await fetch('objects.csv')).text()); window.__v = ['20ft container', 'AU pallet', 'IBC 1000 L'].map((n, i) => { const o = l.find(x => x.label === n); return w.addShape({ ...o, label: 'View ' + n, position: [i * 3.5, o.dims.y / 2, i * 2 - 2], quaternion: [0, 0, 0, 1] }, null, true); }); });
  const seen = () => S(() => { const w = window.__showcase, v = new w.THREE.Vector3(); w.camera.updateMatrixWorld(); return w.shapes.length >= 3 && w.shapes.every(s => { const h = w.C.scaleOf(s.d.type, s.d.dims).multiplyScalar(0.5); return [-1, 1].every(x => [-1, 1].every(y => [-1, 1].every(z => { v.set(x * h.x, y * h.y, z * h.z).applyMatrix4(s.group.matrixWorld).project(w.camera); return Math.abs(v.x) <= 1.001 && Math.abs(v.y) <= 1.001 && v.z < 1; }))); }); });
  for (const v of ['Whole room', 'Top', 'Front', 'Back', 'Left', 'Right', 'Inside']) {
    await b(v).click(); await sleep(200);
    check(`${v} view`, v === 'Inside' ? await S(() => Math.abs(window.__showcase.camera.position.y - 1.6) < 1e-6 && window.__showcase.camera.fov > 100) : await seen()); if (['Whole room', 'Top', 'Inside'].includes(v)) await shot('view-' + v.toLowerCase().replace(' ', '-'));
  }
  await b('Whole room').click();

  // Pen.
  const doodle = async () => { await page.mouse.move(120, 300); await page.mouse.down(); for (let i = 1; i <= 20; i++) await page.mouse.move(120 + i * 8, 300 + Math.sin(i / 3) * 40); await page.mouse.up(); };
  await b('Pen').click(); await page.getByRole('button', { name: 'red', exact: true }).click(); await doodle();
  check('Whiteboard drawings from the headset show on their board', await S(() => { const w = window.__showcase, n = w.shapes[0].d.name; w.room.drawings.push({ color: 'black', width: 0.005, board: n, points: [[0, 0, 0], [0.1, 0, 0]] }); w.select(null); const l = w.marks.children.at(-1), ok = Math.abs(l.geometry.attributes.instanceStart.getX(0) - w.shapes[0].group.position.x) < 1e-5; w.room.drawings.pop(); w.select(null); return ok; }));
  check('Pen draws in the 3D view, in the colour you picked', await S(() => { const d = window.__showcase.room.drawings.at(-1); return d?.color === 'red' && d.points.length > 10 && d.width === 0.005; }));
  await shot('pen'); await b('Undo').click(); check('Undo takes the doodle away', await S(() => window.__showcase.room.drawings.every(d => d.color !== 'red'))); await b('Done').click();
  check('The headset gets doodles in colours it knows', await S(() => Object.keys(window.__showcase.C.PEN).sort().join()) === [...require('fs').readFileSync(path.join(ROOT, 'native/scripts/main.gd'), 'utf8').match(/const PEN_COLORS := \{([\s\S]*?)\}/)[1].matchAll(/"(\w+)": Color/g)].map(m => m[1]).sort().join());

  await S(() => { const w = window.__showcase; for (const s of w.shapes.filter(s => s.d.name.startsWith('View '))) { w.room.shapes.splice(w.room.shapes.indexOf(s.d), 1); w.shapes.splice(w.shapes.indexOf(s), 1); s.free(); } w.select(null); });

  // Lens choice and motion sensors.
  const lens = await S(() => { const { C, THREE } = window.__showcase, d = (id, label) => ({ kind: 'videoinput', deviceId: id, label }), cams = [d('a', 'camera2 1, facing front'), d('b', 'camera2 0, facing back'), d('c', 'camera2 2, facing back'), d('e', 'camera2 3, facing back')];
    const f = (...a) => new THREE.Vector3(0, 0, -1).applyQuaternion(C.phoneQuaternion(...a)).toArray().map(v => +v.toFixed(3) + 0);
    return { known: C.rankLenses(cams, [{ id: '0', tan: 0.7 }, { id: '2', tan: 0.25 }, { id: '3', tan: 1.3 }]).map(l => l.deviceId).join(''), guess: C.rankLenses(cams).map(l => l.deviceId).join(''), up: f(0, 90, 0), down: f(0, 0, 0), left: f(90, 90, 0) }; });
  check('Widest back lens first, front camera never', lens.known === 'ebc' && lens.guess === 'ceb', JSON.stringify(lens));
  check('Sensors: upright looks ahead, flat looks down, turning left looks left', lens.up.join() === '0,0,-1' && lens.down.join() === '0,-1,0' && lens.left.join() === '-1,0,0');

  // AR: put the room down, then Box it round a 0.8 x 0.5 x 0.6 m object turned 30 degrees.
  await b('View in AR').click(); await page.waitForFunction(() => window.__showcase.ar, null, { timeout: 15000 });
  check('AR asks for floor finding and on-screen buttons', await S(() => window.__asked.requiredFeatures.includes('hit-test') && window.__asked.optionalFeatures.includes('dom-overlay') && window.__asked.domOverlay.root.id === 'ui'));
  const eye = [0, 0.1, 1.2];
  const aim = (to, from = eye) => S(([f, t]) => { const { THREE } = window.__showcase, m = new THREE.Matrix4().lookAt(new THREE.Vector3(...f), new THREE.Vector3(...t), new THREE.Vector3(0, 1, 0)), q = new THREE.Quaternion().setFromRotationMatrix(m), d = window.__phone; d.position.set(f[0], f[1] + 1.6, f[2]); d.quaternion.set(q.x, q.y, q.z, q.w); }, [from, to]).then(() => sleep(250));
  const tapMid = async () => { await page.mouse.click(200, 380); await sleep(120); };
  await aim([0.4, -1.4, -0.6]); await shot('place'); await tapMid();
  const fl = await S(() => ({ y: window.__showcase.content.position.y, x: window.__showcase.content.position.x, m: window.__showcase.mode, v: window.__showcase.content.visible }));
  check('Tap puts the room on the real floor', Math.abs(fl.y + 1.4) < 0.01 && Math.abs(fl.x - 0.4) < 0.02 && fl.m === 'edit' && fl.v, JSON.stringify(fl));
  await S(() => { window.__drift = 0.1; }); await sleep(250);
  check('The room follows its anchor when tracking corrects itself', await S(() => window.__anchors === 1 && Math.abs(window.__showcase.content.position.x - 0.5) < 0.02), await S(() => window.__showcase.content.position.x));
  await S(() => { window.__drift = 0; }); await sleep(250);
  await b('Box it').click();
  const a30 = Math.PI / 6, cen = [0.1, -1.0], corner = (u, w) => [cen[0] + u * Math.cos(a30) + w * Math.sin(a30), -1.4, cen[1] - u * Math.sin(a30) + w * Math.cos(a30)];
  const cs = [corner(-0.4, 0.25), corner(0.4, 0.25), corner(0.4, -0.25), corner(-0.4, -0.25)];
  for (const c of cs) { await aim(c); await tapMid(); }
  check('Four taps, four corners on the floor', await S(() => window.__showcase.corners.length === 4 && window.__showcase.corners.every(c => Math.abs(c.y) < 1e-6)));
  await shot('box-outline');
  await aim([cs[0][0] + 0.04, -1.4, cs[0][2] + 0.03]); await tapMid();
  check('Tapping the first corner closes it', await S(() => window.__showcase.mode) === 'height');
  const mid = [(cs[0][0] + cs[1][0]) / 2, -0.8, (cs[0][2] + cs[1][2]) / 2];
  await aim(mid); await shot('box-height'); await tapMid();
  await page.getByLabel('Height mm').waitFor({ timeout: 5000 }).catch(() => {});
  const mm = async l => Number(await page.getByLabel(l).inputValue()), got = [await mm('Length mm'), await mm('Width mm'), await mm('Height mm')];
  check('The box is 800 x 500 x 600 mm (within 1 cm)', Math.abs(got[0] - 800) <= 10 && Math.abs(got[1] - 500) <= 10 && Math.abs(got[2] - 600) <= 10, got.join(' x '));
  await page.getByLabel('Height mm').fill('610'); await page.getByLabel('Name', { exact: true }).fill('Esky'); await shot('box-save');
  await b(link ? 'Save and send' : 'Save').click();
  if (link) check('Save and send puts it in the headset\'s Custom tab', await toast("Esky is in the headset's Custom tab"));
  await page.waitForFunction(() => window.__showcase.shapes.at(-1)?.d.name === 'Esky');
  const box = await S(() => { const w = window.__showcase, s = w.shapes.at(-1), p = s.group.getWorldPosition(new w.THREE.Vector3()); return { name: s.d.name, y: s.d.dims.y, p: p.toArray(), n: w.customs.length, vol: s.d.outline.vfrac }; });
  check('It stands where the real one is, typed height kept', box.name === 'Esky' && box.y === 0.61 && Math.hypot(box.p[0] - cen[0], box.p[2] - cen[1]) < 0.015 && Math.abs(box.p[1] - (-1.4 + 0.305)) < 0.005, JSON.stringify(box));
  if (link) {
    const onHs = JSON.parse(fs.readFileSync(path.join(home, 'godot/app_userdata/Framespace/custom_objects.json')));
    check('The headset saved it with its outline', onHs.some(o => o.label === 'Esky' && o.outline.poly.length === 4 && Math.abs(o.dims.y - 0.61) < 1e-6));
  }
  await shot('ar-room');
  check('Every button is on screen', await S(() => [...document.querySelectorAll('#dock button')].every(x => { const r = x.getBoundingClientRect(); return r.left >= 0 && r.right <= innerWidth && r.bottom <= innerHeight; })));
  await S(() => window.__showcase.select(null)); await b('Tape').click(); await aim(cs[0]); await tapMid(); await aim(cs[1]); await tapMid();
  const tape = await S(() => window.__showcase.room.measurements.at(-1));
  check('Tape measures 80 cm', tape && Math.abs(tape.distance_m - 0.8) < 0.01, tape?.distance_m);
  await b('Done').click();

  // Pen in AR: 1 m out from the phone, and it stays when the phone moves.
  await aim([0.4, -0.8, -1.2]); await b('Pen').click(); await doodle();
  const ink = () => S(() => { const w = window.__showcase, d = w.room.drawings.at(-1), inv = w.ar.cam.matrixWorld.clone().invert(); return { n: d.points.length, z: d.points.map(p => -w.content.localToWorld(new w.THREE.Vector3(...p)).applyMatrix4(inv).z), p: w.content.localToWorld(new w.THREE.Vector3(...d.points[0])).toArray(), s: (v => [(v.x + 1) / 2 * innerWidth, (1 - v.y) / 2 * innerHeight])(w.content.localToWorld(new w.THREE.Vector3(...d.points[0])).project(w.ar.cam)) }; });
  const i0 = await ink(); await shot('ar-pen');
  check('A doodle in AR hangs 1 m out, right under your finger', i0.n > 10 && i0.z.every(z => Math.abs(z - 1) < 1e-3) && Math.hypot(i0.s[0] - 120, i0.s[1] - 300) < 2, i0.s.join());
  await aim([0.4, -0.8, -1.2], [1, 0.2, 0.6]); const i1 = await ink();
  check('It stays there when you walk away', Math.hypot(...i1.p.map((v, i) => v - i0.p[i])) < 1e-3 && Math.abs(i1.z[0] - 1) > 0.05);
  await b('Done').click();

  // Wide camera: same spot, real camera behind, sensors turn it, and back to AR with the room still in place.
  const tilt = a => S(a => { window.__tilt = a; clearInterval(window.__tiltT); const go = () => window.dispatchEvent(new DeviceOrientationEvent('deviceorientation', { alpha: window.__tilt, beta: window.__beta, gamma: 0 })); go(); window.__tiltT = setInterval(go, 30); }, a);
  await S(() => { window.__beta = 90; const w = window.__showcase, d = window.__phone, q = new w.THREE.Quaternion(d.quaternion.x, d.quaternion.y, d.quaternion.z, d.quaternion.w); q.setFromAxisAngle(new w.THREE.Vector3(0, 1, 0), w.C.yawOf(q)); d.quaternion.set(q.x, q.y, q.z, q.w); });   // held level: the emulator's zero point tilts with the phone, a real one doesn't await sleep(200);
  await page.waitForFunction(() => Math.abs(window.__showcase.ar.cam.matrixWorld.elements[9]) < 1e-4);   // slow computers draw late
  await tilt(200);
  const spot = () => S(() => { const w = window.__showcase, c = w.ar ? w.ar.cam : w.camera, m = w.content.matrixWorld.clone().invert().multiply(c.matrixWorld), p = new w.THREE.Vector3(), q = new w.THREE.Quaternion(); m.decompose(p, q, new w.THREE.Vector3()); return { p: p.toArray(), yaw: w.C.yawOf(q) }; });
  const w0 = await spot();
  await b('Wide').click(); await page.waitForFunction(() => window.__showcase.wide?.stream && document.getElementById('cam').videoWidth > 0 && document.getElementById('cam').currentTime > 0, null, { timeout: 20000 }); await sleep(200);
  const w1 = await spot();
  check('Wide shows the camera with the room in the same place', w1.p.every((v, i) => Math.abs(v - w0.p[i]) < 1e-3) && Math.abs(w1.yaw - w0.yaw) < 1e-3 && !(await S(() => window.__showcase.ar)), JSON.stringify([w0, w1]));
  const lensFov = () => S(() => window.__showcase.camera.fov);
  await S(() => { window.__showcase.wide.lens.tan = 1.25; dispatchEvent(new Event('resize')); }); await sleep(100); const wf = await lensFov(); await shot('wide');
  check('An ultrawide lens sees over 95° on an upright phone', wf > 95, wf);
  await tilt(230); await sleep(200); const w2 = await spot();
  check('Turning the phone 30° turns the view 30°', Math.abs(Math.atan2(Math.sin(w2.yaw - w1.yaw), Math.cos(w2.yaw - w1.yaw)) - Math.PI / 6) < 0.01);
  check('Every wide button is on screen', await S(() => [...document.querySelectorAll('#dock button')].every(x => { const r = x.getBoundingClientRect(); return r.left >= 0 && r.right <= innerWidth && r.bottom <= innerHeight; })));
  await b('Pen').click(); await doodle(); check('Pen works in the wide view, 1 m out', await S(() => { const w = window.__showcase, d = w.room.drawings.at(-1), z = -new w.THREE.Vector3(...d.points[3]).applyMatrix4(w.camera.matrixWorldInverse).z; return Math.abs(z - 1) < 1e-3; })); await b('Done').click();
  await page.mouse.move(200, 330); await page.mouse.down(); await page.mouse.move(260, 330, { steps: 5 }); await page.mouse.up(); await sleep(100);
  check('Dragging lines the room up by hand', (await spot()).yaw > w2.yaw + 0.05); await S(y => { window.__showcase.wide.yaw -= y; }, (await spot()).yaw - w2.yaw);
  await tilt(200); await sleep(100); await b('Walk (AR)').click(); await page.waitForFunction(() => window.__showcase.ar && window.__showcase.mode === 'edit', null, { timeout: 15000 }); await sleep(300);
  const w3 = await spot();              // a new AR session has its own zero point, so compare where you stand in the room
  check('Back in AR, you stand in the same place in the room and the camera is off', w3.p.every((v, i) => Math.abs(v - w0.p[i]) < 0.02) && Math.abs(w3.yaw - w0.yaw) < 0.01 && await S(() => !document.getElementById('cam').srcObject && !window.__showcase.wide), JSON.stringify([w0, w3]));
  await S(() => clearInterval(window.__tiltT));
  await b('Leave AR').click(); await page.waitForFunction(() => !window.__showcase.ar);
  check('Leaving AR goes back to the 3D view', await b('View in AR').isVisible());

  if (link) {
    const name = await S(() => window.__showcase.room.name);
    await b('Send').click(); check('The room goes back as a copy', await toast('(phone)'));
    const dir = path.join(home, 'godot/app_userdata/Framespace/rooms'), rooms = fs.readdirSync(dir).map(f => JSON.parse(fs.readFileSync(path.join(dir, f))));
    check('...with the new objects, and the original untouched', rooms.some(r => r.name === name + ' (phone)' && r.shapes.length === base + 2) && rooms.some(r => r.name === name && r.shapes.length === base), rooms.map(r => r.name + ':' + r.shapes.length).join(', '));
    check('Doodles reach the headset with their colour', rooms.some(r => r.name === name + ' (phone)' && r.drawings.filter(d => d.color === 'red' && d.points.length > 10).length === 2), rooms.map(r => r.drawings.length).join());
    pressSend(); await page.waitForFunction(b => window.__showcase.shapes.length === b, base, { timeout: 15000 }).catch(() => {});
    await page.getByRole('button', { name: 'Back to rooms' }).click(); await page.getByText('(phone edits)').waitFor({ timeout: 5000 }).catch(() => {});
    check('Sending again keeps your phone changes under another name', await page.getByText('(phone edits)').count() === 1);
  } else await page.getByRole('button', { name: 'Back to rooms' }).click();
  await shot('home-full');
  await open();
  check('Rooms and custom objects are still there after a restart', await page.locator('#rooms .item').count() >= 1 && await page.locator('#customs').getByText('Esky').count() === 1);
  await page.locator('#file').setInputFiles({ name: 'x.json', mimeType: 'application/json', buffer: Buffer.from('{"a":1}') });
  check('A file that isn\'t a room is refused', await toast("isn't a Framespace room"));
  const wires = await S(async () => { const { C } = window.__showcase; const l = C.parseObjects(await (await fetch('objects.csv')).text()); return { n: l.length, ok: l.every(o => { const p = C.wirePoints(o.type, o.outline); C.solidGeometry(o.type, o.dims, o.outline); return p.length >= 6 && p.length % 6 === 0 && p.every(Number.isFinite); }) }; });
  const nObj = require('fs').readFileSync(require('path').join(__dirname, '..', '..', 'objects.csv'), 'utf8').split('\n').filter(l => l.trim() && !l.startsWith('#') && !l.startsWith('name,')).length;
  check(`All ${nObj} objects (counted from objects.csv) draw as wireframes`, wires.n === nObj && wires.ok, wires.n);
  check('No script errors', !errors.length, errors.slice(0, 3).join(' | '));
  await browser.close();
})().catch(async e => { bad++; console.log('FAIL  stopped early --', e.stack, await last?.()); }).finally(() => { procs.forEach(p => p.kill()); console.log(`\n${n - bad}/${n} checks passed`); process.exit(bad ? 1 : 0); });
