type RGB = number[];

function blend(base: RGB, overlay: RGB, amount: number): RGB {
  return base.map((c, i) => Math.round(c + (overlay[i] - c) * amount));
}

function luminance(rgb: RGB): number {
  const [r, g, b] = rgb.map((c) => {
    const s = c / 255;
    return s <= 0.04045 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4;
  });
  return r * 0.2126 + g * 0.7152 + b * 0.0722;
}

function contrast(a: number, b: number) {
  return (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05);
}

export function applyAppearance(color: string, opacity: number) {
  const rgb = /^#[a-f\d]{6}$/i.test(color)
    ? color
        .slice(1)
        .match(/../g)!
        .map((s) => parseInt(s, 16))
    : [19, 32, 43];
  const alpha = Number.isFinite(opacity)
    ? Math.min(1, Math.max(0.1, opacity / 100))
    : 0.94;
  const lum = luminance(rgb);
  const dark = contrast(lum, 1) > contrast(lum, 0);
  const ink = dark ? [255, 255, 255] : [0, 0, 0];
  const backing = dark ? [0, 0, 0] : [255, 255, 255];
  // Even a white desktop behind a dark card (or black behind a light one)
  // must leave the labels readable. Back only the areas that carry content.
  const worstBackdrop = blend(ink, rgb, alpha);
  let guard = 0;
  while (
    contrast(
      luminance(blend(worstBackdrop, backing, guard / 100)),
      luminance(ink),
    ) < 4.6
  )
    guard++;
  const worstLum = luminance(blend(worstBackdrop, backing, guard / 100));
  function readable(seed: RGB) {
    for (let amount = 0; amount <= 100; amount += 2) {
      const candidate = blend(seed, ink, amount / 100);
      if (contrast(luminance(candidate), worstLum) >= 4.5) return candidate;
    }
    return ink;
  }
  const accent = readable(dark ? [116, 234, 211] : [0, 95, 86]);
  const root = document.documentElement;
  root.dataset.theme = dark ? "dark" : "light";
  root.style.colorScheme = dark ? "dark" : "light";
  const tones = {
    surface: rgb,
    ink: readable(dark ? [239, 246, 248] : [17, 28, 34]),
    muted: readable(dark ? [167, 189, 199] : [68, 84, 92]),
    accent,
    "on-accent":
      contrast(luminance(accent), 0) >= contrast(luminance(accent), 1)
        ? [0, 0, 0]
        : [255, 255, 255],
    error: readable(dark ? [255, 178, 164] : [146, 40, 35]),
    backing,
  };
  for (const [name, value] of Object.entries(tones))
    root.style.setProperty("--" + name, value.join(" "));
  root.style.setProperty("--alpha", String(alpha));
  root.style.setProperty("--guard", String(guard / 100));
}
