#!/usr/bin/env node
import fs from 'node:fs/promises';
import path from 'node:path';
import process from 'node:process';
import sharp from 'sharp';

function parseArgs(argv) {
  const args = {};
  for (let i = 0; i < argv.length; i += 1) {
    const token = argv[i];
    if (!token.startsWith('--')) throw new Error(`Unexpected argument: ${token}`);
    const key = token.slice(2);
    if (key === 'help') args.help = true;
    else {
      const value = argv[i + 1];
      if (!value || value.startsWith('--')) throw new Error(`Missing value for --${key}`);
      args[key] = value;
      i += 1;
    }
  }
  return args;
}

function esc(value = '') {
  return String(value).replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;').replaceAll("'", '&apos;');
}

function clamp(value, min, max) {
  return Math.min(max, Math.max(min, value));
}

function wrapText(text, maxChars) {
  const words = String(text ?? '').trim().split(/\s+/).filter(Boolean);
  const lines = [];
  let line = '';
  for (const word of words) {
    const candidate = line ? `${line} ${word}` : word;
    if (candidate.length > maxChars && line) {
      lines.push(line);
      line = word;
    } else line = candidate;
  }
  if (line) lines.push(line);
  return lines;
}

function textBlock({ text, x, y, maxWidth, fontSize, lineHeight, fill, weight = 500, family, maxLines }) {
  const maxChars = Math.max(8, Math.floor(maxWidth / (fontSize * 0.54)));
  const lines = wrapText(text, maxChars).slice(0, maxLines ?? 4);
  const tspans = lines.map((line, index) => `<tspan x="${x}" dy="${index === 0 ? 0 : lineHeight}">${esc(line)}</tspan>`).join('');
  return `<text x="${x}" y="${y}" fill="${esc(fill)}" font-family="${esc(family)}" font-size="${fontSize}" font-weight="${weight}" letter-spacing="-0.02em">${tspans}</text>`;
}

function assertColor(value, label) {
  if (typeof value !== 'string' || !/^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(value)) {
    throw new Error(`${label} must be a hex color such as #18202b`);
  }
  return value;
}

function fitAspect(box, ratio) {
  let fittedWidth = box.width;
  let fittedHeight = fittedWidth / ratio;
  if (fittedHeight > box.height) {
    fittedHeight = box.height;
    fittedWidth = fittedHeight * ratio;
  }
  return {
    x: Math.round(box.x + (box.width - fittedWidth) / 2),
    y: Math.round(box.y + (box.height - fittedHeight) / 2),
    width: Math.round(fittedWidth),
    height: Math.round(fittedHeight),
  };
}

function getLayout(layout, width, height, screenshot, content, sourceRatio = 16 / 9) {
  const margin = Math.round(Math.min(width, height) * 0.075);
  const boxes = {
    'hero-left': {
      image: { x: Math.round(width * 0.48), y: Math.round(height * 0.14), width: Math.round(width * 0.45), height: Math.round(height * 0.72) },
      content: { x: margin, y: Math.round(height * 0.30), width: Math.round(width * 0.34), align: 'left' },
    },
    'hero-right': {
      image: { x: margin, y: Math.round(height * 0.14), width: Math.round(width * 0.45), height: Math.round(height * 0.72) },
      content: { x: Math.round(width * 0.57), y: Math.round(height * 0.30), width: Math.round(width * 0.34), align: 'left' },
    },
    centered: {
      image: { x: Math.round(width * 0.14), y: Math.round(height * 0.08), width: Math.round(width * 0.72), height: Math.round(height * 0.55) },
      content: { x: Math.round(width * 0.07), y: Math.round(height * 0.78), width: Math.round(width * 0.86), align: 'center' },
    },
    'split-panel': {
      image: { x: Math.round(width * 0.42), y: Math.round(height * 0.12), width: Math.round(width * 0.53), height: Math.round(height * 0.76) },
      content: { x: margin, y: Math.round(height * 0.31), width: Math.round(width * 0.30), align: 'left' },
    },
  };
  const chosen = boxes[layout];
  if (!chosen) throw new Error(`Unknown layout "${layout}". Use hero-left, hero-right, centered, or split-panel.`);
  const autoImage = fitAspect(chosen.image, sourceRatio);
  return {
    image: { ...autoImage, ...(screenshot ?? {}) },
    content: { ...chosen.content, ...(content ?? {}) },
  };
}

function makeSvg(spec, geometry, frame) {
  const { width, height, background, accent, secondary, text, muted } = spec;
  const c = geometry.content;
  const im = geometry.image;
  const typography = spec.typography ?? {};
  const family = typography.family ?? 'Arial, Helvetica, sans-serif';
  const titleSize = Number(typography.titleSize ?? Math.round(Math.min(width, height) * 0.073));
  const bodySize = Number(typography.bodySize ?? Math.round(Math.min(width, height) * 0.027));
  const eyebrowSize = Number(typography.eyebrowSize ?? Math.round(Math.min(width, height) * 0.016));
  const center = c.align === 'center';
  const anchor = center ? 'middle' : 'start';
  const textX = center ? c.x + c.width / 2 : c.x;
  const maxTextWidth = c.width;
  const titleLines = wrapText(spec.content?.title ?? '', Math.max(9, Math.floor(maxTextWidth / (titleSize * 0.53)))).slice(0, 3);
  const titleMarkup = titleLines.map((line, index) => `<tspan x="${textX}" dy="${index === 0 ? 0 : Math.round(titleSize * 1.08)}">${esc(line)}</tspan>`).join('');
  const titleY = c.y;
  const titleBottom = titleY + Math.max(0, titleLines.length - 1) * Math.round(titleSize * 1.08);
  const subtitleY = titleBottom + Math.round(titleSize * 1.05) + Math.round(bodySize * 0.9);
  const subtitleMaxChars = Math.max(8, Math.floor(maxTextWidth / (bodySize * 0.54)));
  const subtitleLines = spec.content?.subtitle ? wrapText(spec.content.subtitle, subtitleMaxChars).slice(0, 3) : [];
  const lastSubtitleBaseline = subtitleY + Math.max(0, subtitleLines.length - 1) * Math.round(bodySize * 1.48);
  const badgeText = spec.content?.badge;
  const badgeWidth = badgeText ? Math.min(c.width, Math.max(150, badgeText.length * bodySize * 0.58 + 46)) : 0;
  const badgeX = center ? textX - badgeWidth / 2 : c.x;
  const badgeY = Math.min(height - 24, lastSubtitleBaseline + Math.round(bodySize * 2.1));
  const badgeVisible = Boolean(badgeText) && badgeY - bodySize - 12 > lastSubtitleBaseline + bodySize * 0.35;
  const eyebrow = spec.content?.eyebrow;
  const eyebrowY = Math.max(eyebrowSize + 4, c.y - Math.round(titleSize * 1.45));
  const lineX1 = center ? textX - 26 : c.x;
  const lineX2 = center ? textX + 26 : c.x + Math.min(76, c.width * 0.18);
  const imageRadius = Number(frame.radius ?? Math.round(Math.min(width, height) * 0.022));
  const imageStroke = Number(frame.strokeWidth ?? 2);
  const panel = spec.layout === 'split-panel' ? `<path d="M0 0 H${Math.round(width * 0.39)} V${height} H0 Z" fill="${esc(secondary)}" opacity="0.96"/>` : '';
  const decorative = spec.decoration ?? {};
  const orb = decorative.orb === false ? '' : `<circle cx="${Math.round(width * 0.94)}" cy="${Math.round(height * 0.05)}" r="${Math.round(Math.min(width, height) * 0.16)}" fill="none" stroke="${esc(accent)}" stroke-width="2" opacity="0.09"/>`;
  const ring = decorative.ring === false ? '' : `<circle cx="${Math.round(width * 0.04)}" cy="${Math.round(height * 0.94)}" r="${Math.round(Math.min(width, height) * 0.12)}" fill="none" stroke="${esc(accent)}" stroke-width="2" opacity="0.08"/>`;
  const accentLine = decorative.accentLine === false ? '' : `<path d="M${lineX1} ${eyebrowY + Math.round(eyebrowSize * 0.95)} H${lineX2}" stroke="${esc(accent)}" stroke-width="4" stroke-linecap="round"/>`;
  const badge = badgeVisible ? `<rect x="${badgeX}" y="${badgeY - bodySize - 12}" width="${badgeWidth}" height="${Math.round(bodySize * 2.3)}" rx="${Math.round(bodySize * 0.85)}" fill="${esc(accent)}" opacity="0.14"/><text x="${badgeX + badgeWidth / 2}" y="${badgeY}" fill="${esc(text)}" font-family="${esc(family)}" font-size="${Math.round(bodySize * 0.78)}" font-weight="700" text-anchor="middle" letter-spacing="0.01em">${esc(badgeText)}</text>` : '';
  const frameShadow = `<rect x="${im.x}" y="${im.y + 10}" width="${im.width}" height="${im.height}" rx="${imageRadius}" fill="#000000" opacity="0.22" filter="url(#shadow)"/>`;
  const frameBase = `<rect x="${im.x - imageStroke}" y="${im.y - imageStroke}" width="${im.width + imageStroke * 2}" height="${im.height + imageStroke * 2}" rx="${imageRadius + imageStroke}" fill="${esc(frame.fill ?? '#0d1118')}" stroke="${esc(frame.stroke ?? '#ffffff')}" stroke-opacity="${frame.strokeOpacity ?? 0.18}" stroke-width="${imageStroke}"/>`;
  const frameEdge = frame.innerLine === false ? '' : `<rect x="${im.x}" y="${im.y}" width="${im.width}" height="${im.height}" rx="${imageRadius}" fill="none" stroke="#ffffff" stroke-opacity="0.12" stroke-width="1"/>`;
  const backgroundSvg = `<defs><linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${esc(background)}"/><stop offset="1" stop-color="${esc(secondary)}"/></linearGradient><filter id="shadow" x="-30%" y="-30%" width="160%" height="180%"><feGaussianBlur stdDeviation="18"/></filter></defs>${spec.backgroundStyle === 'flat' ? `<rect width="${width}" height="${height}" fill="${esc(background)}"/>` : `<rect width="${width}" height="${height}" fill="url(#bg)"/>`}`;
  const headline = `<text x="${textX}" y="${titleY}" fill="${esc(text)}" font-family="${esc(family)}" font-size="${titleSize}" font-weight="${typography.titleWeight ?? 760}" text-anchor="${anchor}" letter-spacing="-0.04em">${titleMarkup}</text>`;
  const eyebrowMarkup = eyebrow ? `<text x="${textX}" y="${eyebrowY}" fill="${esc(accent)}" font-family="${esc(family)}" font-size="${eyebrowSize}" font-weight="700" text-anchor="${anchor}" letter-spacing="0.12em">${esc(eyebrow.toUpperCase())}</text>` : '';
  const subtitle = spec.content?.subtitle ? textBlock({
    text: spec.content.subtitle,
    x: textX,
    y: subtitleY,
    maxWidth: maxTextWidth,
    fontSize: bodySize,
    lineHeight: Math.round(bodySize * 1.48),
    fill: muted,
    weight: 450,
    family,
    maxLines: 3,
  }).replace('<text ', `<text text-anchor="${anchor}" `) : '';
  const dotGrid = decorative.dotGrid ? `<g fill="${esc(accent)}" opacity="0.15">${Array.from({ length: 5 }, (_, row) => Array.from({ length: 8 }, (_, col) => `<circle cx="${width - 120 + col * 18}" cy="${height - 110 + row * 18}" r="2"/>`).join('')).join('')}</g>` : '';

  return `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}" viewBox="0 0 ${width} ${height}">${backgroundSvg}${panel}${orb}${ring}${dotGrid}${frameShadow}${frameBase}<!--SCREENSHOT_LAYER-->${eyebrowMarkup}${accentLine}${headline}${subtitle}${badge}${frameEdge}</svg>`;
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  if (args.help) {
    console.log('Usage: node compose.mjs --spec <composition.json>\nPaths inside the spec are resolved relative to the spec file.');
    return;
  }
  if (!args.spec) throw new Error('Missing --spec <composition.json>');
  const specPath = path.resolve(args.spec);
  const raw = JSON.parse(await fs.readFile(specPath, 'utf8'));
  if (typeof raw.source !== 'string' || typeof raw.output !== 'string') throw new Error('Both source and output paths are required strings.');
  const baseDir = path.dirname(specPath);
  const resolve = (p) => path.isAbsolute(p) ? p : path.resolve(baseDir, p);
  const sourcePath = resolve(raw.source);
  const outputPath = resolve(raw.output);
  if (path.extname(outputPath).toLowerCase() !== '.png') throw new Error('The output path must end in .png. An editable .svg companion is written automatically.');
  const width = Number(raw.canvas?.width ?? 1920);
  const height = Number(raw.canvas?.height ?? 1080);
  if (![width, height].every(Number.isInteger) || width < 320 || height < 320 || width > 10000 || height > 10000) {
    throw new Error('Canvas width/height must be integers between 320 and 10000.');
  }
  const canvas = {
    width,
    height,
    background: assertColor(raw.canvas?.background ?? '#111722', 'canvas.background'),
    secondary: assertColor(raw.canvas?.secondary ?? '#1b2635', 'canvas.secondary'),
    accent: assertColor(raw.canvas?.accent ?? '#a7d8c5', 'canvas.accent'),
    text: assertColor(raw.canvas?.text ?? '#f4f5f6', 'canvas.text'),
    muted: assertColor(raw.canvas?.muted ?? '#c0c8d2', 'canvas.muted'),
  };
  if (!raw.content?.title) throw new Error('content.title is required.');
  if (!raw.source || !raw.output) throw new Error('Both source and output paths are required.');
  await fs.access(sourcePath);
  if (await fs.stat(outputPath).catch(() => null)) throw new Error(`Refusing to overwrite existing output: ${outputPath}`);
  await fs.mkdir(path.dirname(outputPath), { recursive: true });

  const layout = raw.layout ?? 'hero-left';
  const frame = raw.frame ?? {};
  const sourceMeta = await sharp(sourcePath).metadata();
  const sourceRatio = (sourceMeta.width ?? 16) / (sourceMeta.height ?? 9);
  const geometry = getLayout(layout, width, height, raw.screenshot, raw.placement, sourceRatio);
  const inset = clamp(Number(frame.inset ?? 0), 0, Math.floor(Math.min(geometry.image.width, geometry.image.height) / 5));
  const targetWidth = geometry.image.width - inset * 2;
  const targetHeight = geometry.image.height - inset * 2;
  if (targetWidth < 100 || targetHeight < 100) throw new Error('Screenshot placement is too small after frame inset.');

  const backgroundSvg = Buffer.from(makeSvg({ ...canvas, ...raw, width, height, layout, content: raw.content }, geometry, frame));
  const screenshotBuffer = await sharp(sourcePath)
    .rotate()
    .resize(targetWidth, targetHeight, {
      fit: raw.screenshot?.fit === 'cover' ? 'cover' : 'contain',
      position: raw.screenshot?.position ?? 'centre',
      background: { r: 0, g: 0, b: 0, alpha: 0 },
      withoutEnlargement: false,
    })
    .png()
    .toBuffer();

  const cornerRadius = clamp(Number(frame.radius ?? 22) - inset, 0, Math.floor(Math.min(targetWidth, targetHeight) / 2));
  const roundedMask = Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${targetWidth}" height="${targetHeight}"><rect width="${targetWidth}" height="${targetHeight}" rx="${cornerRadius}" fill="#ffffff"/></svg>`);
  const clippedScreenshot = await sharp(screenshotBuffer)
    .composite([{ input: roundedMask, blend: 'dest-in' }])
    .png()
    .toBuffer();
  const screenshotX = geometry.image.x + inset;
  const screenshotY = geometry.image.y + inset;
  const editableSvgPath = raw.editableSvg === false
    ? null
    : raw.editableSvgPath ? resolve(raw.editableSvgPath) : outputPath.replace(/\.png$/i, '.svg');
  if (editableSvgPath && await fs.stat(editableSvgPath).catch(() => null)) {
    throw new Error(`Refusing to overwrite existing editable SVG: ${editableSvgPath}`);
  }
  const imageLayer = `<image x="${screenshotX}" y="${screenshotY}" width="${targetWidth}" height="${targetHeight}" href="data:image/png;base64,${clippedScreenshot.toString('base64')}" preserveAspectRatio="none"/>`;
  const finalSvg = backgroundSvg.toString().replace('<!--SCREENSHOT_LAYER-->', imageLayer);
  if (editableSvgPath) {
    await fs.mkdir(path.dirname(editableSvgPath), { recursive: true });
    await fs.writeFile(editableSvgPath, finalSvg, 'utf8');
  }
  await sharp(Buffer.from(finalSvg)).png({ compressionLevel: 9 }).toFile(outputPath);
  const metadata = await sharp(outputPath).metadata();
  console.log(`Rendered ${outputPath}`);
  if (editableSvgPath) console.log(`Editable vector layout + embedded gameplay image: ${editableSvgPath}`);
  console.log(`Canvas: ${metadata.width}x${metadata.height} | Layout: ${layout} | Source: ${sourcePath}`);
  console.log('This is a designed promotional composition. Keep the unmodified source capture separately for gameplay evidence.');
}

main().catch((error) => {
  console.error(`Composition failed: ${error.message}`);
  process.exitCode = 1;
});
