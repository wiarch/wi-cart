#!/usr/bin/env node
/**
 * Fetch Venezuelan products from Open Food Facts and write a clean catalog JSON
 * for offline seed into WI-Cart.
 *
 * Usage: node scripts/fetch-productos-ve.mjs
 * Output: apps/mobile/assets/catalog/productos-ve.json
 * Fallback if OFF is down: node scripts/build-productos-ve-fallback.mjs
 */
import { createHash, randomUUID } from 'crypto';
import { mkdir, writeFile } from 'fs/promises';
import path from 'path';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const OUT = path.join(
  __dirname,
  '..',
  'apps',
  'mobile',
  'assets',
  'catalog',
  'productos-ve.json',
);

const PAGES = [1, 2, 3, 4, 5, 6];
const PAGE_SIZE = 50;
const LOCAL_BRANDS = [
  'polar',
  'pampero',
  'nestle',
  'nestlé',
  'kraft',
  'mavesa',
  'margarita',
  'primor',
  'hercules',
  'hércules',
  'savoy',
  'plenium',
  'ricomida',
  'kellogg',
  'pepsico',
  'cocacola',
  'coca-cola',
  'pepsi',
  'alpina',
  'parmalat',
  'la campeona',
  'pasteurizadora',
  'san simón',
  'san simon',
  'harina pan',
  'premial',
  'yuky',
  'toddy',
  'maggi',
];

function uuidFromBarcode(code) {
  // Deterministic UUID-ish id so re-seeds do not duplicate rows.
  const hex = createHash('sha1').update(`wicart:ve:${code}`).digest('hex');
  return [
    hex.slice(0, 8),
    hex.slice(8, 12),
    `5${hex.slice(13, 16)}`,
    `a${hex.slice(17, 20)}`,
    hex.slice(20, 32),
  ].join('-');
}

function pickName(p) {
  return (
    p.product_name_es ||
    p.product_name ||
    p.generic_name_es ||
    p.generic_name ||
    ''
  )
    .toString()
    .trim();
}

function pickBrand(p) {
  const raw = (p.brands || p.brand || '').toString().trim();
  if (!raw) return '';
  return raw.split(',')[0].trim();
}

function pickCategory(p) {
  const tags = Array.isArray(p.categories_tags) ? p.categories_tags : [];
  const es = tags.find((t) => String(t).startsWith('es:'));
  const raw = es || tags[0] || p.categories || 'supermercado';
  return String(raw)
    .replace(/^([a-z]{2}):/, '')
    .replace(/-/g, ' ')
    .trim()
    .replace(/\b\w/g, (c) => c.toUpperCase());
}

function pickImage(p) {
  return (
    p.image_front_small_url ||
    p.image_small_url ||
    p.image_front_url ||
    p.image_url ||
    null
  );
}

function scoreProduct(code, brand) {
  let s = 0;
  if (code.startsWith('759')) s += 50;
  const b = brand.toLowerCase();
  if (LOCAL_BRANDS.some((x) => b.includes(x))) s += 30;
  if (/^\d{8,14}$/.test(code)) s += 10;
  return s;
}

function priceFor(name, category) {
  const blob = `${name} ${category}`.toLowerCase();
  let base = 1.2;
  if (/leche|yogurt|queso|lact/.test(blob)) base = 1.8;
  if (/arroz|pasta|harina|aceite|azucar|azúcar/.test(blob)) base = 1.5;
  if (/cafe|café|chocolate|galleta/.test(blob)) base = 2.2;
  if (/cerveza|refresco|jugo|bebida/.test(blob)) base = 1.1;
  if (/limpieza|jabon|jabón|deterg/.test(blob)) base = 2.5;
  if (/carne|pollo|jamon|jamón/.test(blob)) base = 3.5;
  // Stable pseudo-random from name.
  const h = createHash('md5').update(name).digest()[0];
  const jitter = 0.7 + (h / 255) * 0.9;
  return Math.round(base * jitter * 100) / 100;
}

async function fetchPage(page) {
  // ve.openfoodfacts.org often 503; world API v2 is stable.
  const fields = [
    'code',
    'product_name',
    'product_name_es',
    'generic_name',
    'generic_name_es',
    'brands',
    'categories_tags',
    'categories',
    'image_front_small_url',
    'image_small_url',
    'image_front_url',
    'image_url',
  ].join(',');
  const url =
    `https://world.openfoodfacts.org/api/v2/search` +
    `?countries_tags_en=venezuela` +
    `&page_size=${PAGE_SIZE}&page=${page}` +
    `&fields=${fields}`;
  for (let attempt = 1; attempt <= 4; attempt++) {
    const res = await fetch(url, {
      headers: {
        'User-Agent': 'WI-Cart/1.0 (catalog-seed; local-dev)',
        Accept: 'application/json',
      },
    });
    if (res.ok) return res.json();
    if (attempt === 4) {
      throw new Error(`OFF page ${page}: HTTP ${res.status}`);
    }
    await new Promise((r) => setTimeout(r, 1500 * attempt));
  }
  throw new Error(`OFF page ${page}: unreachable`);
}

async function main() {
  const byCode = new Map();
  for (const page of PAGES) {
    process.stdout.write(`Fetching page ${page}… `);
    const data = await fetchPage(page);
    const products = Array.isArray(data.products) ? data.products : [];
    console.log(`${products.length} raw`);
    for (const p of products) {
      const code = String(p.code || p._id || '').replace(/\D/g, '');
      const nombre = pickName(p);
      const marca = pickBrand(p);
      if (!code || code.length < 8 || !nombre || !marca) continue;
      const score = scoreProduct(code, marca);
      const row = {
        id: uuidFromBarcode(code),
        codigo_barras: code,
        nombre,
        marca,
        categoria: pickCategory(p),
        imagen_url: pickImage(p),
        precio_usd: priceFor(nombre, pickCategory(p)),
        _score: score,
      };
      const prev = byCode.get(code);
      if (!prev || row._score > prev._score) byCode.set(code, row);
    }
  }

  const ranked = [...byCode.values()].sort((a, b) => b._score - a._score);
  // Prefer 759 / local brands, but keep a broad catalog.
  const preferred = ranked.filter((r) => r._score >= 40);
  const rest = ranked.filter((r) => r._score < 40);
  const picked = [...preferred, ...rest].slice(0, 400).map((r) => {
    const { _score, ...clean } = r;
    return clean;
  });

  await mkdir(path.dirname(OUT), { recursive: true });
  const payload = {
    source: 'openfoodfacts-ve',
    generated_at: new Date().toISOString(),
    count: picked.length,
    products: picked,
  };
  await writeFile(OUT, JSON.stringify(payload, null, 2), 'utf8');
  console.log(`Wrote ${picked.length} products → ${OUT}`);
  console.log(`Sample id: ${picked[0]?.id || randomUUID()}`);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
