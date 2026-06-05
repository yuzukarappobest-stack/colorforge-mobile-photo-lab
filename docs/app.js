const canvas = document.getElementById("previewCanvas");
const ctx = canvas.getContext("2d", { willReadFrequently: true });
const emptyState = document.getElementById("emptyState");
const photoInput = document.getElementById("photoInput");
const controlsRoot = document.getElementById("controls");
const beforeButton = document.getElementById("beforeButton");
const resetButton = document.getElementById("resetButton");
const downloadButton = document.getElementById("downloadButton");

const state = {
  image: null,
  original: null,
  previewMax: 1800,
  showBefore: false,
  lut: null,
  values: {
    exposure: 0,
    brightness: 0,
    contrast: 1,
    saturation: 1,
    vibrance: 0,
    temperature: 6500,
    tint: 0,
    saturationCompression: 0,
    density: 0,
    halationRange: 0,
    halationBlur: 0,
    halationStrength: 0,
    halationColor: 0,
    orton: 0,
    filmBlur: 0,
    filmSharpness: 0,
    noise: 0,
    noiseSize: 0.15,
    heatHazeStrength: 0,
    heatHazeDetail: 0.45,
    lutAmount: 0
  }
};

const sections = [
  {
    title: "基本補正",
    controls: [
      ["exposure", "露出", -0.5, 0.5, 0.01],
      ["brightness", "明るさ", -0.08, 0.08, 0.001],
      ["contrast", "コントラスト", 0.82, 1.32, 0.01]
    ]
  },
  {
    title: "全体の色",
    controls: [
      ["saturationCompression", "彩度圧縮", 0, 1, 0.01],
      ["saturation", "彩度", 0, 2, 0.01],
      ["vibrance", "自然な彩度", -1, 1, 0.01],
      ["temperature", "色温度", 2500, 10000, 50],
      ["tint", "色被り補正", -80, 80, 1],
      ["density", "Density", -1, 1, 0.01]
    ]
  },
  {
    title: "効果",
    controls: [
      ["orton", "オートン効果", 0, 1, 0.01],
      ["halationRange", "ハレーション 範囲", 0, 1, 0.01],
      ["halationBlur", "ハレーション ぼかし", 0, 1, 0.01],
      ["halationStrength", "ハレーション 強さ", 0, 1, 0.01],
      ["halationColor", "ハレーション 色", 0, 1, 0.01],
      ["filmBlur", "Film Resolution ブラー", 0, 1, 0.01],
      ["filmSharpness", "Film Resolution シャープネス", 0, 1, 0.01],
      ["noise", "ノイズ", 0, 1, 0.01],
      ["noiseSize", "ノイズ 粒子サイズ", 0, 1, 0.01]
    ]
  },
  {
    title: "ベータ機能",
    controls: [
      ["heatHazeStrength", "陽炎 強度", 0, 1, 0.01],
      ["heatHazeDetail", "陽炎 細かさ", 0, 1, 0.01]
    ]
  },
  {
    title: "LUT",
    extra: "lut",
    controls: [
      ["lutAmount", "LUT 適用度", 0, 1, 0.01]
    ]
  }
];

function buildControls() {
  controlsRoot.innerHTML = "";
  sections.forEach((section, sectionIndex) => {
    const wrapper = document.createElement("section");
    wrapper.className = `section ${sectionIndex === 0 ? "open" : ""}`;

    const toggle = document.createElement("button");
    toggle.className = "section-toggle";
    toggle.type = "button";
    toggle.innerHTML = `<span>${section.title}</span><span>⌄</span>`;
    toggle.addEventListener("click", () => wrapper.classList.toggle("open"));
    wrapper.appendChild(toggle);

    const body = document.createElement("div");
    body.className = "section-body";

    if (section.extra === "lut") {
      const file = document.createElement("input");
      file.type = "file";
      file.accept = ".cube";
      file.addEventListener("change", handleLutFile);
      body.appendChild(file);

      const label = document.createElement("div");
      label.className = "slider-head";
      label.innerHTML = `<strong id="lutName">LUT未読み込み</strong><span>.cube</span>`;
      body.appendChild(label);
    }

    section.controls.forEach(([key, label, min, max, step]) => {
      body.appendChild(sliderRow(key, label, min, max, step));
    });

    wrapper.appendChild(body);
    controlsRoot.appendChild(wrapper);
  });
}

function sliderRow(key, label, min, max, step) {
  const row = document.createElement("label");
  row.className = "slider-row";
  const head = document.createElement("span");
  head.className = "slider-head";
  const value = document.createElement("span");
  value.id = `${key}Value`;
  value.textContent = formatValue(state.values[key]);
  head.innerHTML = `<strong>${label}</strong>`;
  head.appendChild(value);

  const input = document.createElement("input");
  input.type = "range";
  input.min = min;
  input.max = max;
  input.step = step;
  input.value = state.values[key];
  input.addEventListener("input", () => {
    state.values[key] = Number(input.value);
    value.textContent = formatValue(state.values[key]);
    scheduleRender();
  });

  row.append(head, input);
  return row;
}

function formatValue(value) {
  if (Math.abs(value) >= 100) return String(Math.round(value));
  return Number(value).toFixed(2);
}

photoInput.addEventListener("change", async () => {
  const file = photoInput.files?.[0];
  if (!file) return;
  const bitmap = await createImageBitmap(file, { imageOrientation: "from-image" });
  loadBitmap(bitmap);
});

beforeButton.addEventListener("click", () => {
  state.showBefore = !state.showBefore;
  beforeButton.textContent = state.showBefore ? "補正後を表示" : "補正前を表示";
  render();
});

resetButton.addEventListener("click", () => {
  const defaults = {
    exposure: 0,
    brightness: 0,
    contrast: 1,
    saturation: 1,
    vibrance: 0,
    temperature: 6500,
    tint: 0,
    saturationCompression: 0,
    density: 0,
    halationRange: 0,
    halationBlur: 0,
    halationStrength: 0,
    halationColor: 0,
    orton: 0,
    filmBlur: 0,
    filmSharpness: 0,
    noise: 0,
    noiseSize: 0.15,
    heatHazeStrength: 0,
    heatHazeDetail: 0.45,
    lutAmount: 0
  };
  Object.assign(state.values, defaults);
  buildControls();
  render();
});

downloadButton.addEventListener("click", () => {
  if (!state.original) return;
  const url = canvas.toDataURL("image/jpeg", 0.95);
  const link = document.createElement("a");
  link.href = url;
  link.download = `colorforge-web-${Date.now()}.jpg`;
  link.click();
});

async function handleLutFile(event) {
  const file = event.target.files?.[0];
  if (!file) return;
  const text = await file.text();
  state.lut = parseCube(text);
  const name = document.getElementById("lutName");
  if (name) name.textContent = state.lut ? file.name : "LUT読み込み失敗";
  scheduleRender();
}

function loadBitmap(bitmap) {
  const scale = Math.min(1, state.previewMax / Math.max(bitmap.width, bitmap.height));
  canvas.width = Math.round(bitmap.width * scale);
  canvas.height = Math.round(bitmap.height * scale);
  ctx.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
  state.original = ctx.getImageData(0, 0, canvas.width, canvas.height);
  state.image = state.original;
  emptyState.style.display = "none";
  render();
}

let renderToken = 0;
function scheduleRender() {
  const token = ++renderToken;
  requestAnimationFrame(() => {
    if (token === renderToken) render();
  });
}

function render() {
  if (!state.original) return;
  if (state.showBefore) {
    ctx.putImageData(state.original, 0, 0);
    return;
  }

  let image = cloneImageData(state.original);
  image = applyPixelAdjustments(image);

  if (state.values.orton > 0.001) image = applyOrton(image, state.values.orton);
  if (state.values.halationStrength > 0.001) image = applyHalation(image);
  if (state.values.heatHazeStrength > 0.001) image = applyHeatHaze(image);
  if (state.values.filmBlur > 0.001) image = boxBlur(image, 1 + Math.round(state.values.filmBlur * 8));
  if (state.values.filmSharpness > 0.001) image = sharpen(image, state.values.filmSharpness);
  if (state.values.noise > 0.001) image = addNoise(image, state.values.noise, state.values.noiseSize);
  if (state.lut && state.values.lutAmount > 0.001) image = applyLut(image, state.lut, state.values.lutAmount);

  ctx.putImageData(image, 0, 0);
}

function cloneImageData(source) {
  return new ImageData(new Uint8ClampedArray(source.data), source.width, source.height);
}

function applyPixelAdjustments(image) {
  const data = image.data;
  const v = state.values;
  const exposure = Math.pow(2, v.exposure);
  const temp = (v.temperature - 6500) / 3500;
  const tint = v.tint / 80;

  for (let i = 0; i < data.length; i += 4) {
    let r = data[i] / 255;
    let g = data[i + 1] / 255;
    let b = data[i + 2] / 255;

    r *= exposure;
    g *= exposure;
    b *= exposure;

    r += v.brightness;
    g += v.brightness;
    b += v.brightness;

    r += temp * 0.055 - tint * 0.02;
    g += tint * 0.045;
    b -= temp * 0.055 + tint * 0.02;

    const luma = luminance(r, g, b);
    const curve = contrastCurve(luma, v.contrast);
    const delta = curve - luma;
    r += delta;
    g += delta;
    b += delta;

    [r, g, b] = adjustSaturation(r, g, b, v.saturation, v.vibrance, v.saturationCompression, v.density);

    data[i] = toByte(r);
    data[i + 1] = toByte(g);
    data[i + 2] = toByte(b);
  }
  return image;
}

function contrastCurve(x, contrast) {
  if (Math.abs(contrast - 1) < 0.001) return x;
  const s = smoothstep(0, 1, x);
  const amount = contrast > 1 ? (contrast - 1) * 1.1 : (1 - contrast) * 1.0;
  return clamp(contrast > 1 ? x + (s - x) * amount : x + (x - s) * amount);
}

function adjustSaturation(r, g, b, saturation, vibrance, compression, density) {
  const l = luminance(r, g, b);
  let maxc = Math.max(r, g, b);
  let minc = Math.min(r, g, b);
  let chroma = maxc - minc;
  let satFactor = saturation;
  satFactor *= 1 - compression * smoothstep(0.25, 0.95, chroma) * 0.62;
  satFactor += vibrance * (1 - chroma) * 0.45;
  satFactor += density * chroma * 0.28;
  r = l + (r - l) * satFactor;
  g = l + (g - l) * satFactor;
  b = l + (b - l) * satFactor;
  if (density > 0) {
    const d = density * chroma * 0.08;
    r -= d;
    g -= d;
    b -= d;
  }
  return [r, g, b];
}

function applyOrton(image, amount) {
  const blurred = boxBlur(image, 5 + Math.round(amount * 18));
  const out = cloneImageData(image);
  for (let i = 0; i < out.data.length; i += 4) {
    const opacity = amount * 0.55;
    out.data[i] = mix(out.data[i], (out.data[i] * blurred.data[i]) / 255, opacity);
    out.data[i + 1] = mix(out.data[i + 1], (out.data[i + 1] * blurred.data[i + 1]) / 255, opacity);
    out.data[i + 2] = mix(out.data[i + 2], (out.data[i + 2] * blurred.data[i + 2]) / 255, opacity);
  }
  return out;
}

function applyHalation(image) {
  const v = state.values;
  const maskLayer = cloneImageData(image);
  const threshold = 0.94 - v.halationRange * 0.74;
  for (let i = 0; i < maskLayer.data.length; i += 4) {
    const r = maskLayer.data[i] / 255;
    const g = maskLayer.data[i + 1] / 255;
    const b = maskLayer.data[i + 2] / 255;
    const m = smoothstep(threshold, threshold + 0.28, luminance(r, g, b));
    maskLayer.data[i] = maskLayer.data[i] * m;
    maskLayer.data[i + 1] = maskLayer.data[i + 1] * m;
    maskLayer.data[i + 2] = maskLayer.data[i + 2] * m;
  }
  const glow = boxBlur(maskLayer, 8 + Math.round(v.halationBlur * 70 + v.halationRange * 18));
  const out = cloneImageData(image);
  const warmth = v.halationColor;
  for (let i = 0; i < out.data.length; i += 4) {
    const strength = v.halationStrength * 1.3;
    out.data[i] = screen(out.data[i], glow.data[i] * strength);
    out.data[i + 1] = screen(out.data[i + 1], glow.data[i + 1] * strength * (1 - warmth * 0.22));
    out.data[i + 2] = screen(out.data[i + 2], glow.data[i + 2] * strength * (1 - warmth * 0.58));
  }
  return out;
}

function applyHeatHaze(image) {
  const { heatHazeStrength, heatHazeDetail } = state.values;
  const out = cloneImageData(image);
  const src = image.data;
  const dst = out.data;
  const width = image.width;
  const height = image.height;
  const freq = 0.012 + heatHazeDetail * 0.09;
  const amp = 6 + heatHazeStrength * 86;
  const opacity = Math.min(0.45 + heatHazeStrength * 0.75, 1);

  for (let y = 0; y < height; y += 1) {
    const rowWave = Math.sin(y * freq * 2.7) + Math.sin(y * freq * 7.1) * 0.45;
    for (let x = 0; x < width; x += 1) {
      const columnWave = Math.sin((x + y * 0.35) * freq * 1.8) * 0.35;
      const dx = Math.round((rowWave + columnWave) * amp);
      const sx = clampInt(x + dx, 0, width - 1);
      const si = (y * width + sx) * 4;
      const di = (y * width + x) * 4;
      dst[di] = mix(src[di], src[si], opacity);
      dst[di + 1] = mix(src[di + 1], src[si + 1], opacity);
      dst[di + 2] = mix(src[di + 2], src[si + 2], opacity);
    }
  }
  return out;
}

function addNoise(image, amount, size) {
  const out = cloneImageData(image);
  const block = Math.max(1, Math.round(1 + size * 10));
  for (let y = 0; y < image.height; y += block) {
    for (let x = 0; x < image.width; x += block) {
      const n = (Math.random() - 0.5) * amount * 42;
      for (let yy = 0; yy < block; yy += 1) {
        for (let xx = 0; xx < block; xx += 1) {
          const px = x + xx;
          const py = y + yy;
          if (px >= image.width || py >= image.height) continue;
          const i = (py * image.width + px) * 4;
          out.data[i] = toByte255(out.data[i] + n);
          out.data[i + 1] = toByte255(out.data[i + 1] + n);
          out.data[i + 2] = toByte255(out.data[i + 2] + n);
        }
      }
    }
  }
  return out;
}

function boxBlur(image, radius) {
  radius = Math.max(1, Math.min(radius, 96));
  const out = cloneImageData(image);
  const src = image.data;
  const dst = out.data;
  const width = image.width;
  const height = image.height;
  const step = Math.max(1, Math.floor(radius / 6));
  const samples = [];
  for (let oy = -radius; oy <= radius; oy += step) {
    for (let ox = -radius; ox <= radius; ox += step) {
      if (ox * ox + oy * oy <= radius * radius) samples.push([ox, oy]);
    }
  }
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      let r = 0;
      let g = 0;
      let b = 0;
      for (const [ox, oy] of samples) {
        const sx = clampInt(x + ox, 0, width - 1);
        const sy = clampInt(y + oy, 0, height - 1);
        const si = (sy * width + sx) * 4;
        r += src[si];
        g += src[si + 1];
        b += src[si + 2];
      }
      const di = (y * width + x) * 4;
      dst[di] = r / samples.length;
      dst[di + 1] = g / samples.length;
      dst[di + 2] = b / samples.length;
    }
  }
  return out;
}

function sharpen(image, amount) {
  const blurred = boxBlur(image, 2);
  const out = cloneImageData(image);
  for (let i = 0; i < out.data.length; i += 4) {
    out.data[i] = toByte255(out.data[i] + (out.data[i] - blurred.data[i]) * amount * 1.8);
    out.data[i + 1] = toByte255(out.data[i + 1] + (out.data[i + 1] - blurred.data[i + 1]) * amount * 1.8);
    out.data[i + 2] = toByte255(out.data[i + 2] + (out.data[i + 2] - blurred.data[i + 2]) * amount * 1.8);
  }
  return out;
}

function parseCube(text) {
  const lines = text.split(/\r?\n/);
  let size = 0;
  const values = [];
  for (const raw of lines) {
    const line = raw.split("#")[0].trim();
    if (!line) continue;
    const parts = line.split(/\s+/);
    if (parts[0] === "LUT_3D_SIZE") {
      size = Number(parts[1]);
      continue;
    }
    if (parts.length >= 3 && !Number.isNaN(Number(parts[0]))) {
      values.push([Number(parts[0]), Number(parts[1]), Number(parts[2])]);
    }
  }
  if (!size || values.length !== size * size * size) return null;
  return { size, values };
}

function applyLut(image, lut, amount) {
  const out = cloneImageData(image);
  const max = lut.size - 1;
  for (let i = 0; i < out.data.length; i += 4) {
    const r = out.data[i] / 255;
    const g = out.data[i + 1] / 255;
    const b = out.data[i + 2] / 255;
    const ri = Math.round(r * max);
    const gi = Math.round(g * max);
    const bi = Math.round(b * max);
    const [lr, lg, lb] = lut.values[(bi * lut.size + gi) * lut.size + ri];
    out.data[i] = mix(out.data[i], lr * 255, amount);
    out.data[i + 1] = mix(out.data[i + 1], lg * 255, amount);
    out.data[i + 2] = mix(out.data[i + 2], lb * 255, amount);
  }
  return out;
}

function luminance(r, g, b) {
  return r * 0.2126 + g * 0.7152 + b * 0.0722;
}

function smoothstep(edge0, edge1, x) {
  const t = clamp((x - edge0) / Math.max(edge1 - edge0, 0.0001));
  return t * t * (3 - 2 * t);
}

function screen(base, blend) {
  return toByte255(255 - ((255 - base) * (255 - Math.min(blend, 255))) / 255);
}

function mix(a, b, t) {
  return a + (b - a) * t;
}

function clamp(value) {
  return Math.min(Math.max(value, 0), 1);
}

function clampInt(value, min, max) {
  return Math.min(Math.max(value, min), max);
}

function toByte(value) {
  return toByte255(value * 255);
}

function toByte255(value) {
  return Math.round(Math.min(Math.max(value, 0), 255));
}

buildControls();
