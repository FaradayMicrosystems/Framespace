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

  const browser = await chromium.launch({ ...(process.env.PW_CHROMIUM ? { executablePath: process.env.PW_CHROMIUM } : {}), args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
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
  await b('Done').click(); await b('Leave AR').click(); await page.waitForFunction(() => !window.__showcase.ar);
  check('Leaving AR goes back to the 3D view', await b('View in AR').isVisible());

  if (link) {
    const name = await S(() => window.__showcase.room.name);
    await b('Send').click(); check('The room goes back as a copy', await toast('(phone)'));
    const dir = path.join(home, 'godot/app_userdata/Framespace/rooms'), rooms = fs.readdirSync(dir).map(f => JSON.parse(fs.readFileSync(path.join(dir, f))));
    check('...with the new objects, and the original untouched', rooms.some(r => r.name === name + ' (phone)' && r.shapes.length === base + 2) && rooms.some(r => r.name === name && r.shapes.length === base), rooms.map(r => r.name + ':' + r.shapes.length).join(', '));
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
