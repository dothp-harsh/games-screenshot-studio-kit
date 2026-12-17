#!/usr/bin/env node
import fs from 'node:fs/promises';
import path from 'node:path';
import process from 'node:process';
import { chromium } from 'playwright';

function parseArgs(argv) {
  const values = {};
  const flags = new Set(['help', 'full-page', 'headed', 'hide-cursor']);
  for (let i = 0; i < argv.length; i += 1) {
    const item = argv[i];
    if (!item.startsWith('--')) throw new Error(`Unexpected argument: ${item}`);
    const key = item.slice(2);
    if (flags.has(key)) values[key] = true;
    else {
      const value = argv[i + 1];
      if (!value || value.startsWith('--')) throw new Error(`Missing value for --${key}`);
      if (key === 'wait-selector') values[key] = [...(values[key] ?? []), value];
      else values[key] = value;
      i += 1;
    }
  }
  return values;
}

function usage() {
  console.log(`Game Screenshot Studio — capture helper

Required:
  --url <http://localhost:5173>
  --out <directory>
  --name <filename-without-extension>

Optional:
  --width <1920>            Viewport width
  --height <1080>           Viewport height
  --wait-ms <1200>          Extra settle delay after load
  --timeout-ms <30000>      Navigation/selector timeout
  --actions <actions.json>  Deterministic interaction steps
  --wait-selector <css>     Wait for selector (repeatable)
  --full-page               Capture the full page
  --headed                  Show Chromium instead of headless mode
  --hide-cursor             Hide CSS cursor for the captured frame

Example:
  node capture.mjs --url http://localhost:5173 --out ../../screenshots/raw/desktop --name menu --width 1920 --height 1080`);
}

const ACTION_TYPES = new Set(['click', 'dblclick', 'fill', 'press', 'selectOption', 'waitForSelector', 'wait', 'hover']);

async function runAction(page, action, timeout) {
  if (!action || typeof action !== 'object' || !ACTION_TYPES.has(action.type)) {
    throw new Error(`Unsupported action type: ${action?.type ?? '(missing)'}`);
  }
  const selector = action.selector;
  switch (action.type) {
    case 'click':
      if (!selector) throw new Error('click action requires selector');
      await page.locator(selector).click({ timeout });
      break;
    case 'dblclick':
      if (!selector) throw new Error('dblclick action requires selector');
      await page.locator(selector).dblclick({ timeout });
      break;
    case 'fill':
      if (!selector || typeof action.value !== 'string') throw new Error('fill action requires selector and string value');
      await page.locator(selector).fill(action.value, { timeout });
      break;
    case 'press':
      if (!selector || typeof action.key !== 'string') throw new Error('press action requires selector and key');
      await page.locator(selector).press(action.key, { timeout });
      break;
    case 'selectOption':
      if (!selector || action.value === undefined) throw new Error('selectOption action requires selector and value');
      await page.locator(selector).selectOption(action.value, { timeout });
      break;
    case 'waitForSelector':
      if (!selector) throw new Error('waitForSelector action requires selector');
      await page.locator(selector).waitFor({ state: action.state ?? 'visible', timeout });
      break;
    case 'wait': {
      const ms = Number(action.ms ?? 500);
      if (!Number.isFinite(ms) || ms < 0 || ms > 60000) throw new Error('wait ms must be between 0 and 60000');
      await page.waitForTimeout(ms);
      break;
    }
    case 'hover':
      if (!selector) throw new Error('hover action requires selector');
      await page.locator(selector).hover({ timeout });
      break;
    default:
      throw new Error(`Unsupported action type: ${action.type}`);
  }
  if (action.afterMs) {
    const delay = Number(action.afterMs);
    if (!Number.isFinite(delay) || delay < 0 || delay > 60000) throw new Error('afterMs must be between 0 and 60000');
    await page.waitForTimeout(delay);
  }
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  if (args.help) return usage();
  for (const required of ['url', 'out', 'name']) {
    if (!args[required]) throw new Error(`Missing required --${required}`);
  }
  const width = Number(args.width ?? 1920);
  const height = Number(args.height ?? 1080);
  const waitMs = Number(args['wait-ms'] ?? 1200);
  const timeout = Number(args['timeout-ms'] ?? 30000);
  if (![width, height, waitMs, timeout].every(Number.isFinite) || width < 240 || height < 240 || waitMs < 0 || timeout < 1000) {
    throw new Error('Invalid viewport or timing values. Width/height must be >= 240; wait >= 0; timeout >= 1000.');
  }
  const outputDir = path.resolve(args.out);
  await fs.mkdir(outputDir, { recursive: true });
  const filename = `${args.name.replace(/[^a-zA-Z0-9._-]+/g, '-').replace(/^[-.]+|[-.]+$/g, '') || 'capture'}.png`;
  const outputPath = path.join(outputDir, filename);
  if (await fs.stat(outputPath).catch(() => null)) throw new Error(`Refusing to overwrite existing capture: ${outputPath}`);

  let actions = [];
  if (args.actions) {
    const actionsPath = path.resolve(args.actions);
    const parsed = JSON.parse(await fs.readFile(actionsPath, 'utf8'));
    actions = Array.isArray(parsed) ? parsed : parsed.actions;
    if (!Array.isArray(actions)) throw new Error('Actions JSON must be an array or an object with an actions array.');
  }
  const waitSelectors = args['wait-selector'] ?? [];

  const browser = await chromium.launch({ headless: !args.headed });
  try {
    const context = await browser.newContext({
      viewport: { width, height },
      deviceScaleFactor: 1,
      reducedMotion: 'reduce',
      colorScheme: 'light',
      ignoreHTTPSErrors: false,
    });
    const page = await context.newPage();
    page.setDefaultTimeout(timeout);
    page.on('console', (message) => {
      if (message.type() === 'error') console.warn(`[browser console] ${message.text()}`);
    });
    page.on('pageerror', (error) => console.warn(`[browser page error] ${error.message}`));

    await page.goto(args.url, { waitUntil: 'domcontentloaded', timeout });
    await page.waitForLoadState('networkidle', { timeout: Math.min(timeout, 8000) }).catch(() => {});
    await page.evaluate(async () => {
      if (document.fonts?.ready) await document.fonts.ready;
    }).catch(() => {});

    for (const selector of waitSelectors) {
      await page.locator(selector).waitFor({ state: 'visible', timeout });
    }
    for (const action of actions) await runAction(page, action, timeout);

    if (args['hide-cursor']) {
      await page.addStyleTag({ content: 'html, body, *, *::before, *::after { cursor: none !important; }' });
    }
    if (waitMs > 0) await page.waitForTimeout(waitMs);

    await page.screenshot({
      path: outputPath,
      type: 'png',
      fullPage: Boolean(args['full-page']),
      animations: 'disabled',
      caret: 'hide',
    });
    const size = (await fs.stat(outputPath)).size;
    console.log(`Saved ${outputPath}`);
    console.log(`Viewport: ${width}x${height} | PNG: ${(size / 1024).toFixed(1)} KB`);
    console.log('Reminder: inspect the frame and verify the actual game state before treating it as a selected capture.');
    await context.close();
  } finally {
    await browser.close();
  }
}

main().catch((error) => {
  console.error(`Capture failed: ${error.message}`);
  process.exitCode = 1;
});
