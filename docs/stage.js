// The hero: a playing card drifting and flipping, trailed by itself a moment ago.
// The echoes are drawn from a short history of poses, the same idea as Reflet's delay line.
import * as THREE from 'three';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';

const canvas = document.getElementById('stage');
const figure = canvas.parentElement;
const still = matchMedia('(prefers-reduced-motion: reduce)').matches;

let renderer;
try {
  renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true });
} catch {
  figure.remove();
  throw new Error('WebGL unavailable');
}
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.05;

const scene = new THREE.Scene();
const pmrem = new THREE.PMREMGenerator(renderer);
scene.environment = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;
scene.environmentIntensity = 0.55;

const camera = new THREE.PerspectiveCamera(32, 1, 0.1, 50);
camera.position.set(0, 0, 7.2);

const key = new THREE.SpotLight(0xffe2b4, 60, 0, 0.5, 0.8);
key.position.set(3, 4, 6);
scene.add(key, new THREE.AmbientLight(0xffffff, 0.15));

// ---------- Card faces, painted on canvases

const W = 1.5, H = 2.1, R = 0.11;
const PX = 600;

function spade(ctx, x, y, s) {
  ctx.save();
  ctx.translate(x, y);
  ctx.scale(s / 200, s / 200);
  ctx.beginPath();
  ctx.moveTo(0, -105);
  ctx.bezierCurveTo(-22, -60, -88, -34, -88, 22);
  ctx.bezierCurveTo(-88, 80, -30, 84, -10, 44);
  ctx.quadraticCurveTo(-12, 84, -38, 100);
  ctx.lineTo(38, 100);
  ctx.quadraticCurveTo(12, 84, 10, 44);
  ctx.bezierCurveTo(30, 84, 88, 80, 88, 22);
  ctx.bezierCurveTo(88, -34, 22, -60, 0, -105);
  ctx.fill();
  ctx.restore();
}

function texture(draw) {
  const c = document.createElement('canvas');
  c.width = PX;
  c.height = Math.round((PX * H) / W);
  draw(c.getContext('2d'), c.width, c.height);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = renderer.capabilities.getMaxAnisotropy();
  return t;
}

const front = () => texture((g, w, h) => {
  const paper = g.createLinearGradient(0, 0, w, h);
  paper.addColorStop(0, '#fbf8f1');
  paper.addColorStop(1, '#e6dfd0');
  g.fillStyle = paper;
  g.fillRect(0, 0, w, h);
  g.fillStyle = '#141419';
  spade(g, w / 2, h / 2, 300);
  for (const flip of [false, true]) {
    g.save();
    if (flip) { g.translate(w, h); g.rotate(Math.PI); }
    g.font = '400 92px "Instrument Serif", Georgia, serif';
    g.textAlign = 'center';
    g.fillText('A', 62, 108);
    spade(g, 62, 160, 58);
    g.restore();
  }
});

const back = () => texture((g, w, h) => {
  g.fillStyle = '#151a30';
  g.fillRect(0, 0, w, h);
  const m = 34;
  g.strokeStyle = 'rgba(216,184,120,.9)';
  g.lineWidth = 3;
  g.strokeRect(m, m, w - 2 * m, h - 2 * m);
  g.save();
  g.beginPath();
  g.rect(m + 14, m + 14, w - 2 * m - 28, h - 2 * m - 28);
  g.clip();
  g.strokeStyle = 'rgba(216,184,120,.28)';
  g.lineWidth = 2;
  for (let i = -h; i < w + h; i += 30) {
    g.beginPath(); g.moveTo(i, 0); g.lineTo(i + h, h); g.stroke();
    g.beginPath(); g.moveTo(i, h); g.lineTo(i + h, 0); g.stroke();
  }
  g.restore();
  g.fillStyle = '#151a30';
  g.beginPath(); g.arc(w / 2, h / 2, 92, 0, Math.PI * 2); g.fill();
  g.strokeStyle = 'rgba(216,184,120,.9)';
  g.beginPath(); g.arc(w / 2, h / 2, 92, 0, Math.PI * 2); g.stroke();
  g.fillStyle = 'rgba(216,184,120,.95)';
  spade(g, w / 2, h / 2 + 6, 110);
});

function cardShape() {
  const s = new THREE.Shape();
  const x = -W / 2, y = -H / 2;
  s.moveTo(x + R, y);
  s.lineTo(x + W - R, y); s.quadraticCurveTo(x + W, y, x + W, y + R);
  s.lineTo(x + W, y + H - R); s.quadraticCurveTo(x + W, y + H, x + W - R, y + H);
  s.lineTo(x + R, y + H); s.quadraticCurveTo(x, y + H, x, y + H - R);
  s.lineTo(x, y + R); s.quadraticCurveTo(x, y, x + R, y);
  return s;
}

function faceGeometry(shape) {
  const geo = new THREE.ShapeGeometry(shape, 10);
  const pos = geo.attributes.position, uv = geo.attributes.uv;
  for (let i = 0; i < pos.count; i++) uv.setXY(i, pos.getX(i) / W + 0.5, pos.getY(i) / H + 0.5);
  return geo;
}

// ---------- Build the card and its echoes

const ECHOES = [{ lag: 0.14, alpha: 0.34 }, { lag: 0.28, alpha: 0.2 }, { lag: 0.42, alpha: 0.11 }, { lag: 0.56, alpha: 0.05 }];
const T = 0.006;

await document.fonts.load('92px "Instrument Serif"').catch(() => {});
const shape = cardShape();
const face = faceGeometry(shape);
const frontTex = front(), backTex = back();

function makeCard(frontMat, backMat, edgeMat) {
  const g = new THREE.Group();
  const f = new THREE.Mesh(face, frontMat);
  f.position.z = T;
  const b = new THREE.Mesh(face, backMat);
  b.rotation.y = Math.PI;
  b.position.z = -T;
  g.add(f, b);
  if (edgeMat) {
    const edge = new THREE.ExtrudeGeometry(shape, { depth: 2 * T, bevelEnabled: false, curveSegments: 10 });
    edge.translate(0, 0, -T);
    g.add(new THREE.Mesh(edge, [new THREE.MeshBasicMaterial({ visible: false }), edgeMat]));
  }
  return g;
}

const paper = (map) => new THREE.MeshStandardMaterial({ map, roughness: 0.42, metalness: 0, side: THREE.FrontSide });
const card = makeCard(paper(frontTex), paper(backTex), new THREE.MeshStandardMaterial({ color: 0xe9e2d2, roughness: 0.6 }));
scene.add(card);

const ghost = (map, opacity) => new THREE.MeshBasicMaterial({
  map, transparent: true, opacity, depthWrite: false, color: 0xd8c9a8,
});
const echoes = ECHOES.map(({ alpha }, i) => {
  const e = makeCard(ghost(frontTex, alpha), ghost(backTex, alpha));
  e.renderOrder = -1 - i;
  scene.add(e);
  return e;
});

// ---------- Motion

const pointer = { x: 0, y: 0, tx: 0, ty: 0 };
addEventListener('pointermove', (ev) => {
  const r = canvas.getBoundingClientRect();
  pointer.tx = THREE.MathUtils.clamp(((ev.clientX - r.left) / r.width) * 2 - 1, -1.5, 1.5);
  pointer.ty = THREE.MathUtils.clamp(((ev.clientY - r.top) / r.height) * 2 - 1, -1.5, 1.5);
}, { passive: true });

const ease = (x) => (x <= 0 ? 0 : x >= 1 ? 1 : x * x * (3 - 2 * x));
const euler = new THREE.Euler();

function pose(t) {
  const cycle = 6.5, phase = t % cycle;
  const spin = Math.floor(t / cycle) * Math.PI * 2 + ease((phase - 4.6) / 1.25) * Math.PI * 2;
  euler.set(
    0.16 * Math.sin(t * 0.9) + pointer.y * 0.45,
    spin + 0.38 * Math.sin(t * 0.7) + pointer.x * 0.7,
    0.1 * Math.sin(t * 0.45) - 0.12,
  );
  return {
    t,
    p: new THREE.Vector3(0.42 * Math.sin(t * 0.55) + pointer.x * 0.25, 0.2 * Math.sin(t * 1.1) - pointer.y * 0.15, 0),
    q: new THREE.Quaternion().setFromEuler(euler),
  };
}

const history = [];
function poseAt(t) {
  for (let i = history.length - 1; i >= 0; i--) if (history[i].t <= t) return history[i];
  return history[0];
}

function resize() {
  const { width, height } = canvas.getBoundingClientRect();
  if (!width || !height) return;
  renderer.setSize(width, height, false);
  camera.aspect = width / height;
  camera.updateProjectionMatrix();
}
new ResizeObserver(resize).observe(canvas);
resize();

let visible = true;
new IntersectionObserver(([e]) => { visible = e.isIntersecting; }).observe(canvas);

const clock = new THREE.Clock();
function frame() {
  const t = still ? 1.4 : clock.getElapsedTime();
  pointer.x += (pointer.tx - pointer.x) * 0.06;
  pointer.y += (pointer.ty - pointer.y) * 0.06;

  const now = pose(t);
  card.position.copy(now.p);
  card.quaternion.copy(now.q);
  history.push(now);
  while (history.length && history[0].t < t - 1) history.shift();

  echoes.forEach((e, i) => {
    e.visible = !still;
    const past = poseAt(t - ECHOES[i].lag);
    e.position.copy(past.p).setZ(-0.02 * (i + 1));
    e.quaternion.copy(past.q);
  });
  renderer.render(scene, camera);
}

if (still) {
  frame();
} else {
  renderer.setAnimationLoop(() => { if (visible && !document.hidden) frame(); });
}
figure.classList.add('ready');
