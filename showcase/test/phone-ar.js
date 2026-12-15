// Test only: makes desktop Chromium look like an Android phone with AR. The emulated headset's head is the phone;
// hit tests hit a flat floor at y = -1.4 (phones start at 0 where you hold them) and one 60 cm high box.
import { XRDevice, metaQuest3 } from '/vendor/iwer.module.js';
const FLOOR = -1.4;
const dev = new XRDevice(metaQuest3); dev.installRuntime({ forceInstall: true }); dev.stereoEnabled = false; dev.ipd = 0; dev.position.set(0, 1.6, 0); window.__phone = dev;   // 'local' 0 = 1.6 m up, where the phone is held
const req = navigator.xr.requestSession.bind(navigator.xr);
navigator.xr.requestSession = async (m, o) => {
  const s = await req(m, { requiredFeatures: [], optionalFeatures: [] });
  window.__asked = o;
  s.requestHitTestSource = async () => ({ cancel() {} });
  return s;
};
const F = window.XRFrame.prototype, pose0 = F.getPose; let inFrame = false;
window.__drift = 0;                        // moves the anchor, like ARCore correcting itself
F.getPose = function (space, ref) { return space === 'anchor' ? { transform: { matrix: new Float32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, window.__drift, 0, 0, 1]) } } : pose0.call(this, space, ref); };
F.getHitTestResults = function () { inFrame = true; queueMicrotask(() => { inFrame = false; });
  const ref = window.__showcase.renderer.xr.getReferenceSpace(), p = this.getViewerPose(ref); if (!p) return [];
  const m = p.transform.matrix, o = [m[12], m[13], m[14]], d = [-m[8], -m[9], -m[10]];
  if (d[1] >= -0.01) return [];
  const t = (FLOOR - o[1]) / d[1], x = o[0] + d[0] * t, z = o[2] + d[2] * t;
  return [{ createAnchor: async () => { if (!inFrame) throw new Error('outside a frame'); window.__anchors = (window.__anchors || 0) + 1; return { anchorSpace: 'anchor', delete() {} }; },
    getPose: () => ({ transform: { matrix: new Float32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, x, FLOOR, z, 1]) } }) }];
};
document.head.append(Object.assign(document.createElement('style'), { textContent: '#ui{z-index:99999!important}' }));   // the emulator lifts the canvas over the buttons; Chrome's AR overlay doesn't
