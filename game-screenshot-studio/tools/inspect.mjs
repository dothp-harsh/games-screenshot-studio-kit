#!/usr/bin/env node
import fs from 'node:fs/promises';
import path from 'node:path';
import process from 'node:process';
import sharp from 'sharp';

async function main() {
  const argv = process.argv.slice(2);
  const target = argv.find((arg) => !arg.startsWith('--'));
  const json = argv.includes('--json');
  if (!target || argv.includes('--help')) {
    console.log('Usage: node inspect.mjs <image-file-or-folder> [--json]');
    return;
  }
  const full = path.resolve(target);
  const stat = await fs.stat(full);
  const files = stat.isDirectory()
    ? (await fs.readdir(full)).filter((name) => /\.(png|jpe?g|webp)$/i.test(name)).map((name) => path.join(full, name)).sort()
    : [full];
  const results = [];
  for (const file of files) {
    try {
      const meta = await sharp(file).metadata();
      const fileStat = await fs.stat(file);
      results.push({
        file,
        format: meta.format,
        width: meta.width,
        height: meta.height,
        channels: meta.channels,
        hasAlpha: meta.hasAlpha,
        sizeBytes: fileStat.size,
        passesMinimum: Boolean(meta.width >= 640 && meta.height >= 360),
      });
    } catch (error) {
      results.push({ file, error: error.message, passesMinimum: false });
    }
  }
  if (json) console.log(JSON.stringify(results, null, 2));
  else {
    for (const item of results) {
      if (item.error) console.log(`FAIL ${item.file}: ${item.error}`);
      else console.log(`${item.passesMinimum ? 'OK  ' : 'WARN'} ${item.width}x${item.height} ${item.format} ${(item.sizeBytes / 1024).toFixed(1)} KB  ${item.file}`);
    }
    console.log(`\nInspected ${results.length} image(s); ${results.filter((x) => x.passesMinimum).length} passed the basic 640x360 floor.`);
  }
  if (results.some((item) => item.error)) process.exitCode = 1;
}

main().catch((error) => {
  console.error(`Inspection failed: ${error.message}`);
  process.exitCode = 1;
});
