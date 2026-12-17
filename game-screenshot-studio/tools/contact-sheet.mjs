#!/usr/bin/env node
import fs from 'node:fs/promises';
import path from 'node:path';
import process from 'node:process';
import sharp from 'sharp';

function argsOf(argv) {
  const args = {};
  for (let i = 0; i < argv.length; i += 1) {
    const key = argv[i].replace(/^--/, '');
    if (key === 'help') args.help = true;
    else {
      const value = argv[++i];
      if (!value || value.startsWith('--')) throw new Error(`Missing value for --${key}`);
      args[key] = value;
    }
  }
  return args;
}

async function main() {
  const args = argsOf(process.argv.slice(2));
  if (args.help) return console.log('Usage: node contact-sheet.mjs --input <folder> --output <contact.png> [--columns 3] [--thumb-width 560]');
  if (!args.input || !args.output) throw new Error('Both --input and --output are required.');
  const inputDir = path.resolve(args.input);
  const output = path.resolve(args.output);
  const thumbWidth = Number(args['thumb-width'] ?? 560);
  const files = (await fs.readdir(inputDir)).filter((name) => /\.(png|jpe?g|webp)$/i.test(name)).sort();
  if (!files.length) throw new Error(`No PNG/JPEG/WebP images found in ${inputDir}`);
  const columns = Number(args.columns ?? Math.min(3, files.length));
  if (!Number.isInteger(columns) || columns < 1 || columns > 8 || !Number.isInteger(thumbWidth) || thumbWidth < 120) throw new Error('Invalid columns or thumb width.');
  const gutter = 24;
  const labelHeight = 46;
  const cards = [];
  let maxHeight = 0;
  for (const name of files) {
    const file = path.join(inputDir, name);
    const image = sharp(file);
    const meta = await image.metadata();
    const height = Math.max(100, Math.round(thumbWidth * (meta.height / meta.width)));
    const resized = await image.resize(thumbWidth, height, { fit: 'contain', background: '#e9edf2' }).png().toBuffer();
    const label = Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${thumbWidth}" height="${labelHeight}"><rect width="100%" height="100%" fill="#18202b"/><text x="16" y="29" fill="#f5f6f8" font-family="Arial, sans-serif" font-size="18">${name.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;')}</text></svg>`);
    cards.push({ resized, label, height });
    maxHeight = Math.max(maxHeight, height + labelHeight);
  }
  const rows = Math.ceil(cards.length / columns);
  const width = columns * thumbWidth + (columns + 1) * gutter;
  const height = rows * maxHeight + (rows + 1) * gutter;
  const composites = cards.map((card, index) => {
    const col = index % columns;
    const row = Math.floor(index / columns);
    const left = gutter + col * (thumbWidth + gutter);
    const top = gutter + row * (maxHeight + gutter);
    return [
      { input: card.resized, left, top },
      { input: card.label, left, top: top + card.height },
    ];
  }).flat();
  await fs.mkdir(path.dirname(output), { recursive: true });
  await sharp({ create: { width, height, channels: 3, background: '#dce2e9' } }).composite(composites).png().toFile(output);
  console.log(`Contact sheet: ${output}`);
  console.log(`Images: ${files.length} | Grid: ${columns} columns × ${rows} rows`);
}

main().catch((error) => {
  console.error(`Contact sheet failed: ${error.message}`);
  process.exitCode = 1;
});
