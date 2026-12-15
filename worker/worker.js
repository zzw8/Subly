const UA =
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

const SUPPORTED_CURRENCIES = [
  'CNY', 'USD', 'HKD', 'JPY', 'EUR', 'GBP',
  'TWD', 'KRW', 'SGD', 'CAD', 'AUD',
  'TRY', 'NGN', 'INR', 'ARS', 'UAH', 'BRL', 'PKR',
  'PHP', 'EGP', 'IDR', 'MYR', 'THB', 'VND', 'ZAR', 'COP',
];

const FALLBACK_RATES = {
  CNY: 1.0,
  USD: 7.12,
  HKD: 0.915,
  JPY: 0.047,
  EUR: 7.72,
  GBP: 9.05,
  TWD: 0.22,
  KRW: 0.0052,
  SGD: 5.32,
  CAD: 5.10,
  AUD: 4.68,
  TRY: 0.1305,
  NGN: 0.0049,
  INR: 0.0835,
  ARS: 0.0068,
  UAH: 0.172,
  BRL: 1.21,
  PKR: 0.0255,
  PHP: 0.123,
  EGP: 0.145,
  IDR: 0.00044,
  MYR: 1.61,
  THB: 0.208,
  VND: 0.00028,
  ZAR: 0.395,
  COP: 0.00172,
};

const KV_HISTORY_KEY = 'price_history_v2';
const KV_RATES_KEY = 'rates_latest_v1';
const KV_PRICES_CACHE_KEY = 'prices_latest_v22';
const KV_BATCH_PREFIX = 'prices_batch_';
const KV_BATCH_SUFFIX = '_v22';

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type',
};

function jsonResponse(payload, status = 200, maxAge = 300) {
  return new Response(JSON.stringify(payload, null, 2), {
    status,
    headers: {
      ...CORS_HEADERS,
      'Content-Type': 'application/json; charset=utf-8',
      'Cache-Control': `public, max-age=${maxAge}`,
    },
  });
}

// Per invocation, including redirects. Scheduled runs also make two single-hop rate requests.
function priceFetcher(remaining = 33) {
  return async function fetchText(url, timeoutMs = 11000) {
    const signal = AbortSignal.timeout(timeoutMs);
    for (let hop = 0; hop <= 2; hop++) {
      if (remaining <= 0) throw new Error('Price fetch budget exhausted');
      remaining--;
      const resp = await fetch(url, {
        headers: { 'User-Agent': UA, 'Accept-Language': 'en-US,en;q=0.9' },
        redirect: 'manual', signal,
      });
      if (resp.ok) return resp.text();
      const location = resp.headers.get('Location');
      await resp.body?.cancel();
      if (!location || resp.status < 300 || resp.status >= 400) throw new Error('HTTP ' + resp.status);
      const next = new URL(location, url);
      if (next.protocol !== 'https:' || next.hostname !== new URL(url).hostname) break;
      url = next.href;
    }
    throw new Error('Unsupported redirect');
  };
}

async function fetchJson(url, timeoutMs = 7500) {
  const resp = await fetch(url, {
    redirect: 'manual',
    headers: { Accept: 'application/json', 'User-Agent': 'Subly/1.3 (+https://subly.abits.top)' },
    signal: AbortSignal.timeout(timeoutMs),
  });
  if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
  return resp.json();
}

function decodeEntities(str) {
  return String(str)
    .replace(/&yen;/gi, '¥')
    .replace(/&pound;/gi, '£')
    .replace(/&euro;/gi, '€')
    .replace(/&uuml;/gi, 'ü')
    .replace(/&nbsp;/gi, ' ')
    .replace(/&sup2;/gi, '²')
    .replace(/&sup3;/gi, '³')
    .replace(/&amp;/gi, '&')
    .replace(/&#x([0-9a-f]+);/gi, (_, hex) => String.fromCodePoint(parseInt(hex, 16)))
    .replace(/&#(\d+);/g, (_, dec) => String.fromCodePoint(parseInt(dec, 10)));
}

function stripHtml(html) {
  return decodeEntities(html.replace(/<(script|style)\b[^>]*>[\s\S]*?<\/\1>/gi, ' ')).replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ');
}

function parseLocalizedNumber(raw, opts = {}) {
  const s = String(raw || '').trim();
  if (!s) return null;
  let normalized;
  if (opts.dotAsThousands) {
    normalized = s.replace(/[.,\s]/g, '');
  } else if (opts.commaAsDecimal && s.includes(",")) {
    normalized = s.replace(/[.\s]/g, '').replace(/,/g, '.');
  } else {
    normalized = s.replace(/[,\s]/g, '');
  }
  const v = Number(normalized);
  return Number.isFinite(v) ? v : null;
}

function matchPriceInRange(text, rx, min, max, opts) {
  for (const m of text.matchAll(rx)) {
    const raw = m[1] || m[2];
    const val = parseLocalizedNumber(raw, opts);
    if (val !== null && val >= min && val <= max) {
      return val;
    }
  }
  return null;
}

function matchLargestInRange(text, rx, min, max, opts) {
  let best = null;
  for (const m of text.matchAll(rx)) {
    const raw = m[1] || m[2];
    const val = parseLocalizedNumber(raw, opts);
    if (val !== null && val >= min && val <= max) {
      if (best === null || val > best) best = val;
    }
  }
  return best;
}

// ---- 1. Spotify (24 countries, Individual + Family 6 seats) ----
const SPOTIFY_SPECS = [
  { region: '美国', tier: 'common', currency: 'USD', path: 'us', min: 8, max: 16, fallback: 12.99, familyMax: 25, familyFallback: 19.99,
    recurringRx: /(?:then\s+)?\$\s*(\d+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /\$\s*(\d+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi },
  { region: '香港', tier: 'common', currency: 'HKD', path: 'hk-en', min: 45, max: 95, fallback: 78.00, familyMax: 160, familyFallback: 128.00,
    recurringRx: /(?:then\s+)?HK\$\s*(\d+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /HK\$\s*(\d+(?:\.\d{1,2})?)/gi },
  { region: '台湾', tier: 'common', currency: 'TWD', path: 'tw', min: 120, max: 210, fallback: 149, familyMax: 340, familyFallback: 268,
    recurringRx: /(?:then\s+)?(?:NT)?\$\s*([\d,]+)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:NT)?\$\s*([\d,]+)/gi },
  { region: '日本', tier: 'common', currency: 'JPY', path: 'jp', min: 700, max: 1350, fallback: 1080, familyMax: 2400, familyFallback: 1880,
    recurringRx: /月額[^0-9]{0,8}[¥￥]\s*([\d,]+)/g,
    fallbackRx: /[¥￥]\s*([\d,]+)/g },
  { region: '韩国', tier: 'common', currency: 'KRW', path: 'kr-en', min: 7000, max: 14000, fallback: 10900, familyMax: 22000, familyFallback: 16350,
    recurringRx: /(?:then\s+)?(?:₩|KRW)\s*([\d,]+)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:₩|KRW)\s*([\d,]+)/gi },
  { region: '新加坡', tier: 'common', currency: 'SGD', path: 'sg-en', min: 7, max: 14, fallback: 11.98, familyMax: 24, familyFallback: 18.98,
    recurringRx: /(?:then\s+)?(?:S\$|SGD|\$)\s*(\d+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:S\$|SGD|\$)\s*(\d+(?:\.\d{1,2})?)/gi },
  { region: '英国', tier: 'common', currency: 'GBP', path: 'uk', min: 8, max: 15, fallback: 12.99, familyMax: 25, familyFallback: 19.99,
    recurringRx: /(?:then\s+)?£\s*(\d+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /£\s*(\d+(?:\.\d{1,2})?)/gi },
  { region: '欧洲区', tier: 'common', currency: 'EUR', path: 'de-en', min: 8, max: 15, fallback: 12.99, familyMax: 26, familyFallback: 21.99, opts: { commaAsDecimal: true },
    recurringRx: /(?:then\s+)?€\s*(\d+(?:[.,]\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /€\s*(\d+(?:[.,]\d{1,2})?)/gi },
  { region: '加拿大', tier: 'common', currency: 'CAD', path: 'ca-en', min: 8, max: 16, fallback: 12.69, familyMax: 26, familyFallback: 20.99,
    recurringRx: /(?:then\s+)?(?:CA\$|CAD|\$)\s*(\d+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:CA\$|\$)\s*(\d+(?:\.\d{1,2})?)/gi },
  { region: '澳大利亚', tier: 'common', currency: 'AUD', path: 'au', min: 9, max: 18, fallback: 13.99, familyMax: 28, familyFallback: 23.99,
    recurringRx: /(?:then\s+)?(?:AU\$|A\$|\$)\s*(\d+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:AU\$|A\$|\$)\s*(\d+(?:\.\d{1,2})?)/gi },
  { region: '土耳其', tier: 'low', currency: 'TRY', path: 'tr-en', min: 40, max: 150, fallback: 115.00, familyMax: 260, familyFallback: 195.00,
    recurringRx: /(?:then\s+)?(?:TRY|₺)\s*(\d+(?:[.,]\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:TRY|₺)\s*(\d+(?:[.,]\d{1,2})?)|(\d+(?:[.,]\d{1,2})?)\s*TL/gi },
  { region: '尼日利亚', tier: 'low', currency: 'NGN', path: 'ng', min: 800, max: 2200, fallback: 1300, familyMax: 4200, familyFallback: 2600,
    recurringRx: /(?:then\s+)?(?:NGN|₦)\s*([\d,]+)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:NGN|₦)\s*([\d,]+)/gi },
  { region: '印度', tier: 'low', currency: 'INR', path: 'in-en', min: 80, max: 190, fallback: 139, familyMax: 320, familyFallback: 229,
    recurringRx: /(?:then\s+)?(?:₹|INR)\s*([\d,]+)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:₹|INR)\s*([\d,]+)/gi },
  { region: '乌克兰', tier: 'low', currency: 'USD', path: 'ua-en', min: 3, max: 7, fallback: 4.99, familyMax: 12, familyFallback: 7.99, opts: { commaAsDecimal: true },
    recurringRx: /(?:then\s+)?(\d+(?:[.,]\d{1,2})?)\s*US\$\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(\d+(?:[.,]\d{1,2})?)\s*US\$/gi },
  { region: '巴基斯坦', tier: 'low', currency: 'PKR', path: 'pk-en', min: 220, max: 550, fallback: 379, familyMax: 950, familyFallback: 629,
    recurringRx: /(?:then\s+)?(?:PKR|Rs\.?)\s*([\d,]+)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:PKR|Rs\.?)\s*([\d,]+)/gi },
  { region: '菲律宾', tier: 'low', currency: 'PHP', path: 'ph-en', min: 90, max: 210, fallback: 169, familyMax: 360, familyFallback: 279,
    recurringRx: /(?:then\s+)?(?:₱|PHP)\s*([\d,]+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:₱|PHP)\s*([\d,]+(?:\.\d{1,2})?)/gi },
  { region: '埃及', tier: 'low', currency: 'EGP', path: 'eg-en', min: 40, max: 120, fallback: 79, familyMax: 210, familyFallback: 135,
    recurringRx: /(?:then\s+)?(?:EGP|E£)\s*([\d,]+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:EGP|E£)\s*([\d,]+(?:\.\d{1,2})?)/gi },
  { region: '印尼', tier: 'low', currency: 'IDR', path: 'id-en', min: 35000, max: 80000, fallback: 59900, familyMax: 140000, familyFallback: 95000, opts: { dotAsThousands: true },
    recurringRx: /(?:then\s+)?(?:Rp|IDR)\s*([\d.,]+)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:Rp|IDR)\s*([\d.,]+)/gi },
  { region: '马来西亚', tier: 'low', currency: 'MYR', path: 'my-en', min: 10, max: 22, fallback: 17.50, familyMax: 38, familyFallback: 27.90,
    recurringRx: /(?:then\s+)?(?:RM|MYR)\s*(\d+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:RM|MYR)\s*(\d+(?:\.\d{1,2})?)/gi },
  { region: '泰国', tier: 'low', currency: 'THB', path: 'th-en', min: 90, max: 195, fallback: 149, familyMax: 330, familyFallback: 239,
    recurringRx: /(?:then\s+)?(?:฿|THB)\s*([\d,]+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:฿|THB)\s*([\d,]+(?:\.\d{1,2})?)/gi },
  { region: '越南', tier: 'low', currency: 'VND', path: 'vn-en', min: 35000, max: 90000, fallback: 65000, familyMax: 160000, familyFallback: 99000,
    recurringRx: /(?:then\s+)?(?:₫\s*([\d,]+)|([\d,]+)\s*(?:₫|VND))\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /₫\s*([\d,]+)|([\d,]+)\s*(?:₫|VND)/gi },
  { region: '南非', tier: 'low', currency: 'ZAR', path: 'za-en', min: 45, max: 100, fallback: 69.99, familyMax: 180, familyFallback: 119.99, opts: { commaAsDecimal: true },
    recurringRx: /(?:then\s+)?(?:R|ZAR)\s*(\d+(?:[.,]\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:R|ZAR)\s*(\d+(?:[.,]\d{1,2})?)/gi },
  { region: '巴西', tier: 'low', currency: 'BRL', path: 'br-en', min: 15, max: 32, fallback: 23.90, familyMax: 58, familyFallback: 39.90, opts: { commaAsDecimal: true },
    recurringRx: /(?:then\s+)?R\$\s*(\d+(?:[.,]\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /R\$\s*(\d+(?:[.,]\d{1,2})?)/gi },
  { region: '哥伦比亚', tier: 'low', currency: 'COP', path: 'co-en', min: 10000, max: 25000, fallback: 18500, familyMax: 45000, familyFallback: 29900,
    recurringRx: /(?:then\s+)?COP\s*([\d,]+)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /COP\s*([\d,]+)/gi },
];

async function fetchSpotifyQuotes(fetchText) {
  const results = await Promise.allSettled(
    SPOTIFY_SPECS.map(async (s) => {
      const html = await fetchText(`https://www.spotify.com/${s.path}/premium/`);
      const text = stripHtml(html);
      const found =
        matchPriceInRange(text, s.recurringRx, s.min, s.max, s.opts) ??
        matchPriceInRange(text, s.fallbackRx, s.min, s.max, s.opts);
      const famMin = Math.round((found ?? s.fallback) * 1.28 * 100) / 100;
      const foundFam =
        matchLargestInRange(text, s.recurringRx, famMin, s.familyMax, s.opts) ??
        matchLargestInRange(text, s.fallbackRx, famMin, s.familyMax, s.opts);
      return {
        region: s.region,
        tier: s.tier,
        currency: s.currency,
        amount: found ?? s.fallback,
        familyAmount: foundFam ?? s.familyFallback,
        familySeats: 6,
        live: found !== null,
      };
    })
  );
  return results.map((r, i) =>
    r.status === 'fulfilled'
      ? r.value
      : {
          region: SPOTIFY_SPECS[i].region,
          tier: SPOTIFY_SPECS[i].tier,
          currency: SPOTIFY_SPECS[i].currency,
          amount: SPOTIFY_SPECS[i].fallback,
          familyAmount: SPOTIFY_SPECS[i].familyFallback,
          familySeats: 6,
          live: false,
        }
  );
}

// ---- 2. Netflix 4K (24 countries, 4 concurrent seats) ----
const NETFLIX_SPECS = [
  { region: '香港', tier: 'common', currency: 'HKD', cc: 'hk', min: 80, max: 180, fallback: 118 },
  { region: '台湾', tier: 'common', currency: 'TWD', cc: 'tw', min: 320, max: 700, fallback: 460 },
  { region: '美国', tier: 'common', currency: 'USD', cc: 'us', min: 18, max: 40, fallback: 26.99 },
  { region: '日本', tier: 'common', currency: 'JPY', cc: 'jp', min: 1500, max: 3800, fallback: 2590 },
  { region: '韩国', tier: 'common', currency: 'KRW', cc: 'kr', min: 13000, max: 25000, fallback: 17000 },
  { region: '新加坡', tier: 'common', currency: 'SGD', cc: 'sg', min: 18, max: 38, fallback: 25.98 },
  { region: '英国', tier: 'common', currency: 'GBP', cc: 'gb', min: 14, max: 28, fallback: 18.99 },
  { region: '欧洲区', tier: 'common', currency: 'EUR', cc: 'de', min: 15, max: 30, fallback: 19.99 },
  { region: '加拿大', tier: 'common', currency: 'CAD', cc: 'ca', min: 18, max: 35, fallback: 23.99 },
  { region: '澳大利亚', tier: 'common', currency: 'AUD', cc: 'au', min: 20, max: 40, fallback: 28.99 },
  { region: '土耳其', tier: 'low', currency: 'TRY', cc: 'tr', min: 200, max: 900, fallback: 499.99 },
  { region: '尼日利亚', tier: 'low', currency: 'NGN', cc: 'ng', min: 4000, max: 16000, fallback: 8500 },
  { region: '巴基斯坦', tier: 'low', currency: 'PKR', cc: 'pk', min: 700, max: 2200, fallback: 1100 },
  { region: '印度', tier: 'low', currency: 'INR', cc: 'in', min: 450, max: 1200, fallback: 649 },
  { region: '阿根廷', tier: 'low', currency: 'ARS', cc: 'ar', min: 8000, max: 35000, fallback: 18999 },
  { region: '乌克兰', tier: 'low', currency: 'EUR', cc: 'ua', min: 7, max: 18, fallback: 9.99 },
  { region: '巴西', tier: 'low', currency: 'BRL', cc: 'br', min: 40, max: 95, fallback: 59.90 },
  { region: '菲律宾', tier: 'low', currency: 'PHP', cc: 'ph', min: 400, max: 1000, fallback: 619 },
  { region: '埃及', tier: 'low', currency: 'EGP', cc: 'eg', min: 120, max: 500, fallback: 270 },
  { region: '印尼', tier: 'low', currency: 'IDR', cc: 'id', min: 120000, max: 300000, fallback: 186000 },
  { region: '马来西亚', tier: 'low', currency: 'MYR', cc: 'my', min: 45, max: 110, fallback: 69.90 },
  { region: '泰国', tier: 'low', currency: 'THB', cc: 'th', min: 280, max: 650, fallback: 419 },
  { region: '越南', tier: 'low', currency: 'VND', cc: 'vn', min: 180000, max: 480000, fallback: 318000 },
  { region: '南非', tier: 'low', currency: 'ZAR', cc: 'za', min: 140, max: 380, fallback: 229 },
  { region: '哥伦比亚', tier: 'low', currency: 'COP', cc: 'co', min: 32000, max: 90000, fallback: 50900 },
];

async function fetchNetflixQuotes(fetchText) {
  const results = await Promise.allSettled(
    NETFLIX_SPECS.map(async (s) => {
      const html = await fetchText(`https://help.netflix.com/en/node/24926/${s.cc}`);
      const text = stripHtml(html);
      let found = null;
      const m = text.match(/Premium\s*(?:\*|:)\s*([^/\n]{1,45})\/\s*month/i);
      if (m) {
        const numMatch = m[1].match(/\d[\d.,]*/);
        if (numMatch) {
          const val = parseLocalizedNumber(numMatch[0], { commaAsDecimal: s.cc === 'br' });
          if (val !== null && val >= s.min && val <= s.max) {
            found = val;
          }
        }
      }
      const amt = found ?? s.fallback;
      return {
        region: s.region,
        tier: s.tier,
        currency: s.currency,
        amount: amt,
        familyAmount: amt,
        familySeats: 4,
        live: found !== null,
      };
    })
  );
  return results.map((r, i) =>
    r.status === 'fulfilled'
      ? r.value
      : {
          region: NETFLIX_SPECS[i].region,
          tier: NETFLIX_SPECS[i].tier,
          currency: NETFLIX_SPECS[i].currency,
          amount: NETFLIX_SPECS[i].fallback,
          familyAmount: NETFLIX_SPECS[i].fallback,
          familySeats: 4,
          live: false,
        }
  );
}

// ---- 3. iCloud+ 200GB / 2TB Family Share (25 countries from 1 Apple doc fetch!) ----
const ICLOUD_SPECS = [
  { region: '中国大陆', tier: 'common', currency: 'CNY', anchorRx: /China mainland[^()]{0,16}\(CNY\)/, min: 15, max: 35, fallback: 21.00, familyFallback: 68.00, rx: /[¥￥]\s*([\d,]+(?:\.\d{1,2})?)/g },
  { region: '香港', tier: 'common', currency: 'HKD', anchorRx: /Hong Kong[^()]{0,16}\(HKD\)/, min: 15, max: 35, fallback: 23.00, familyFallback: 78.00, rx: /HK\$\s*(\d+(?:\.\d{1,2})?)/g },
  { region: '台湾', tier: 'common', currency: 'TWD', anchorRx: /Taiwan[^()]{0,16}\(TWD\)/, min: 70, max: 130, fallback: 90, familyFallback: 300, rx: /NT\$\s*([\d,]+)/g },
  { region: '美国', tier: 'common', currency: 'USD', anchorRx: /United States[^()]{0,16}\(USD\)/, min: 2, max: 5, fallback: 2.99, familyFallback: 9.99, rx: /\$\s*(\d+(?:\.\d{1,2})?)/g },
  { region: '日本', tier: 'common', currency: 'JPY', anchorRx: /Japan[^()]{0,16}\(JPY\)/, min: 350, max: 800, fallback: 540, familyFallback: 1700, rx: /[¥￥]\s*([\d,]+)/g },
  { region: '韩国', tier: 'common', currency: 'KRW', anchorRx: /Korea[^()]{0,16}\(KRW\)/, min: 3000, max: 7000, fallback: 4400, familyFallback: 14000, rx: /₩\s*([\d,]+)/g },
  { region: '新加坡', tier: 'common', currency: 'SGD', anchorRx: /Singapore[^()]{0,16}\(SGD\)/, min: 2.5, max: 7, fallback: 3.98, familyFallback: 13.98, rx: /S?\$\s*(\d+(?:\.\d{1,2})?)/g },
  { region: '英国', tier: 'common', currency: 'GBP', anchorRx: /United Kingdom[^()]{0,16}\(GBP\)/, min: 2, max: 5, fallback: 2.99, familyFallback: 8.99, rx: /£\s*(\d+(?:\.\d{1,2})?)/g },
  { region: '欧洲区', tier: 'common', currency: 'EUR', anchorRx: /(?:Euro|Germany|France)[^()]{0,16}\(Eu(?:ro|r)\)/i, min: 2, max: 5, fallback: 2.99, familyFallback: 9.99, rx: /(\d+[.,]\d{2})\s*€|€\s*(\d+[.,]\d{2})/g },
  { region: '加拿大', tier: 'common', currency: 'CAD', anchorRx: /Canada[^()]{0,16}\(CAD\)/, min: 2.5, max: 6, fallback: 3.99, familyFallback: 12.99, rx: /\$\s*(\d+(?:\.\d{1,2})?)/g },
  { region: '澳大利亚', tier: 'common', currency: 'AUD', anchorRx: /Australia[^()]{0,16}\(AUD\)/, min: 3, max: 7, fallback: 4.49, familyFallback: 14.99, rx: /\$\s*(\d+(?:\.\d{1,2})?)/g },
  { region: '土耳其', tier: 'low', currency: 'TRY', anchorRx: /T[üu]rkiye[^()]{0,16}\(TRY\)/, min: 60, max: 350, fallback: 169.99, familyFallback: 519.99, rx: /(\d+(?:\.\d{1,2})?)\s*TL|(?:TRY|₺)\s*(\d+(?:\.\d{1,2})?)/gi },
  { region: '尼日利亚', tier: 'low', currency: 'NGN', anchorRx: /Nigeria[^()]{0,16}\(NGN\)/, min: 2000, max: 9000, fallback: 4500, familyFallback: 14900, rx: /(?:₦|NGN)\s*([\d,]+)/gi },
  { region: '印度', tier: 'low', currency: 'INR', anchorRx: /India[^()]{0,16}\(INR\)/, min: 150, max: 350, fallback: 219, familyFallback: 749, rx: /(?:Rs\.?|₹|INR)\s*([\d,]+)/gi },
  { region: '阿根廷', tier: 'low', currency: 'USD', anchorRx: /Argentina[^()]{0,16}\(USD\)/, min: 2, max: 5, fallback: 2.99, familyFallback: 9.99, rx: /\$\s*(\d+(?:\.\d{1,2})?)/g },
  { region: '巴西', tier: 'low', currency: 'BRL', anchorRx: /Brazil[^()]{0,16}\(BRL\)/, min: 10, max: 35, fallback: 19.90, familyFallback: 66.90, rx: /R\$\s*(\d+(?:[.,]\d{1,2})?)/g },
  { region: '菲律宾', tier: 'low', currency: 'PHP', anchorRx: /Philippines[^()]{0,16}\(PHP\)/, min: 120, max: 320, fallback: 199, familyFallback: 599, rx: /(?:₱|PHP)\s*([\d,]+(?:\.\d{1,2})?)/gi },
  { region: '埃及', tier: 'low', currency: 'EGP', anchorRx: /Egypt[^()]{0,16}\(EGP\)/, min: 80, max: 320, fallback: 179.99, familyFallback: 549.99, rx: /(?:EGP|E£)\s*([\d,]+(?:\.\d{1,2})?)/gi },
  { region: '印尼', tier: 'low', currency: 'IDR', anchorRx: /Indonesia[^()]{0,16}\(IDR\)/, min: 35000, max: 100000, fallback: 59000, familyFallback: 199000, rx: /(?:Rp|IDR)\s*([\d.,]+)/gi },
  { region: '马来西亚', tier: 'low', currency: 'MYR', anchorRx: /Malaysia[^()]{0,16}\(MYR\)/, min: 8, max: 25, fallback: 11.90, familyFallback: 44.90, rx: /(?:RM|MYR)\s*(\d+(?:\.\d{1,2})?)/gi },
  { region: '泰国', tier: 'low', currency: 'THB', anchorRx: /Thailand[^()]{0,16}\(THB\)/, min: 65, max: 180, fallback: 99, familyFallback: 349, rx: /(?:฿|THB)\s*([\d,]+(?:\.\d{1,2})?)/gi },
  { region: '越南', tier: 'low', currency: 'VND', anchorRx: /Vietnam[^()]{0,16}\(VND\)/, min: 45000, max: 150000, fallback: 89000, familyFallback: 249000, rx: /₫\s*([\d.,]+)|([\d.,]+)\s*(?:₫|VND)/gi },
  { region: '南非', tier: 'low', currency: 'ZAR', anchorRx: /South Africa[^()]{0,16}\(ZAR\)/, min: 35, max: 120, fallback: 59.99, familyFallback: 199.99, rx: /(?:R|ZAR)\s*(\d+(?:\.\d{1,2})?)/gi },
  { region: '哥伦比亚', tier: 'low', currency: 'COP', anchorRx: /Colombia[^()]{0,16}\(COP\)/, min: 7000, max: 25000, fallback: 12900, familyFallback: 44900, rx: /(?:COP|\$)\s*([\d.,]+)/gi },
];

async function fetchIcloudQuotes(fetchText) {
  let plain = '';
  try {
    const html = await fetchText('https://support.apple.com/en-us/108047');
    plain = stripHtml(html);
  } catch (_) {}

  return ICLOUD_SPECS.map((s) => {
    let found200 = null;
    let found2tb = null;
    if (plain) {
      const am = plain.match(s.anchorRx);
      if (am && typeof am.index === 'number') {
        const start = am.index + am[0].length;
        const slice = plain.slice(start, start + 150);
        const candidates = [];
        for (const m of slice.matchAll(s.rx)) {
          const val = parseLocalizedNumber(m[1] || m[2], { commaAsDecimal: s.currency === 'EUR' });
          if (Number.isFinite(val)) candidates.push(val);
        }
        if (candidates.length >= 2 && candidates[1] >= s.min && candidates[1] <= s.max) {
          found200 = candidates[1];
          if (candidates.length >= 3 && candidates[2] > found200 * 2.2) {
            found2tb = candidates[2];
          }
        } else {
          const hit = candidates.find((v) => v >= s.min && v <= s.max);
          if (hit !== undefined) found200 = hit;
        }
      }
    }
    return {
      region: s.region,
      tier: s.tier,
      currency: s.currency,
      amount: found200 ?? s.fallback,
      familyAmount: found2tb ?? s.familyFallback,
      familySeats: 6,
      live: found200 !== null,
    };
  });
}

// ---- 4. Apple Music (22 countries live Individual + Family) ----
const APPLE_MUSIC_SPECS = [
  { region: '中国大陆', tier: 'common', currency: 'CNY', url: 'https://www.apple.com.cn/apple-music/', min: 8, max: 16, fallback: 12.00, famMin: 16, famMax: 28, famFallback: 20.00, rx: /RMB\s*(\d+(?:\.\d{1,2})?)/gi },
  { region: '香港', tier: 'common', currency: 'HKD', url: 'https://www.apple.com/hk/en/apple-music/', min: 55, max: 100, fallback: 78.00, famMin: 95, famMax: 165, famFallback: 128.00, rx: /HK\$\s*(\d+(?:\.\d{1,2})?)/gi },
  { region: '台湾', tier: 'common', currency: 'TWD', url: 'https://www.apple.com/tw/apple-music/', min: 130, max: 210, fallback: 165, famMin: 220, famMax: 360, famFallback: 295, rx: /NT\$\s*([\d,]+)/gi },
  { region: '美国', tier: 'common', currency: 'USD', url: 'https://www.apple.com/apple-music/', min: 9, max: 16, fallback: 11.99, famMin: 15, famMax: 28, famFallback: 19.99, rx: /\$\s*(\d+(?:\.\d{1,2})?)/g },
  { region: '日本', tier: 'common', currency: 'JPY', url: 'https://www.apple.com/jp/apple-music/', min: 900, max: 1500, fallback: 1180, famMin: 1500, famMax: 2500, famFallback: 1980, rx: /([\d,]+)\s*円/g },
  { region: '韩国', tier: 'common', currency: 'KRW', url: 'https://www.apple.com/kr/apple-music/', min: 7000, max: 11500, fallback: 8900, famMin: 11500, famMax: 18000, famFallback: 13500, rx: /([\d,]+)\s*원/g },
  { region: '新加坡', tier: 'common', currency: 'SGD', url: 'https://www.apple.com/sg/apple-music/', min: 9, max: 16, fallback: 11.98, famMin: 16, famMax: 28, famFallback: 20.98, rx: /S\$\s*(\d+(?:\.\d{1,2})?)/gi },
  { region: '英国', tier: 'common', currency: 'GBP', url: 'https://www.apple.com/uk/apple-music/', min: 9, max: 16, fallback: 11.99, famMin: 16, famMax: 26, famFallback: 19.99, rx: /£\s*(\d+(?:\.\d{1,2})?)/g },
  { region: '欧洲区', tier: 'common', currency: 'EUR', url: 'https://www.apple.com/de/apple-music/', min: 9, max: 16, fallback: 10.99, famMin: 14, famMax: 25, famFallback: 16.99, opts: { commaAsDecimal: true }, rx: /(\d+(?:[.,]\d{1,2})?)\s*€/g },
  { region: '加拿大', tier: 'common', currency: 'CAD', url: 'https://www.apple.com/ca/apple-music/', min: 9, max: 16, fallback: 10.99, famMin: 14, famMax: 25, famFallback: 16.99, rx: /\$\s*(\d+(?:\.\d{1,2})?)/g },
  { region: '澳大利亚', tier: 'common', currency: 'AUD', url: 'https://www.apple.com/au/apple-music/', min: 10, max: 18, fallback: 12.99, famMin: 16, famMax: 28, famFallback: 19.99, rx: /\$\s*(\d+(?:\.\d{1,2})?)/g },
  { region: '土耳其', tier: 'low', currency: 'TRY', url: 'https://www.apple.com/tr/apple-music/', min: 60, max: 130, fallback: 89.99, famMin: 125, famMax: 240, famFallback: 149.99, opts: { commaAsDecimal: true }, rx: /(\d+(?:[.,]\d{1,2})?)\s*TL/gi },
  { region: '印度', tier: 'low', currency: 'INR', url: 'https://www.apple.com/in/apple-music/', min: 80, max: 190, fallback: 139, famMin: 190, famMax: 340, famFallback: 229, rx: /₹\s*([\d,]+)/g },
  { region: '菲律宾', tier: 'low', currency: 'PHP', url: 'https://www.apple.com/ph/apple-music/', min: 120, max: 210, fallback: 169, famMin: 220, famMax: 380, famFallback: 279, rx: /₱\s*([\d,]+(?:\.\d{1,2})?)/g },
  { region: '印尼', tier: 'low', currency: 'IDR', url: 'https://www.apple.com/id/apple-music/', min: 45000, max: 80000, fallback: 59000, famMin: 80000, famMax: 140000, famFallback: 99000, opts: { dotAsThousands: true }, rx: /Rp\s*([\d.,]+)/gi },
  { region: '马来西亚', tier: 'low', currency: 'MYR', url: 'https://www.apple.com/my/apple-music/', min: 12, max: 24, fallback: 17.90, famMin: 23, famMax: 40, famFallback: 27.90, rx: /RM\s*(\d+(?:\.\d{1,2})?)/gi },
  { region: '泰国', tier: 'low', currency: 'THB', url: 'https://www.apple.com/th/apple-music/', min: 110, max: 200, fallback: 149, famMin: 200, famMax: 340, famFallback: 249, rx: /฿\s*([\d,]+)/g },
  { region: '越南', tier: 'low', currency: 'VND', url: 'https://www.apple.com/vn/apple-music/', min: 45000, max: 85000, fallback: 65000, famMin: 80000, famMax: 150000, famFallback: 99000, opts: { dotAsThousands: true }, rx: /([\d.]+)\s*đ/gi },
  { region: '巴西', tier: 'low', currency: 'BRL', url: 'https://www.apple.com/br/apple-music/', min: 17, max: 32, fallback: 23.90, famMin: 32, famMax: 58, famFallback: 40.90, opts: { commaAsDecimal: true }, rx: /R\$\s*(\d+(?:[.,]\d{1,2})?)/gi },
  { region: '尼日利亚', tier: 'low', currency: 'NGN', url: 'https://www.apple.com/ng/apple-music/', min: 800, max: 2500, fallback: 1300, famMin: 1600, famMax: 4200, famFallback: 2100, rx: /(?:₦|NGN|N)\s*([\d,]+)/gi },
  { region: '埃及', tier: 'low', currency: 'EGP', url: 'https://www.apple.com/eg/apple-music/', min: 40, max: 140, fallback: 79.99, famMin: 90, famMax: 240, famFallback: 129.99, rx: /(?:EGP|E£|LE)\s*([\d,]+(?:\.\d{1,2})?)|([\d.]+)\s*EGP/gi },
  { region: '南非', tier: 'low', currency: 'ZAR', url: 'https://www.apple.com/za/apple-music/', min: 45, max: 100, fallback: 69.99, famMin: 95, famMax: 190, famFallback: 109.99, opts: { commaAsDecimal: true }, rx: /(?:ZAR|R)\s*(\d+(?:[.,]\d{1,2})?)/gi },
  { region: '巴基斯坦', tier: 'low', currency: 'PKR', url: 'https://www.apple.com/pk/apple-music/', min: 200, max: 650, fallback: 349, famMin: 500, famMax: 1100, famFallback: 549, rx: /(?:PKR|Rs\.?)\s*([\d,]+)/gi },
];

async function fetchAppleMusicQuotes(fetchText) {
  const results = await Promise.allSettled(
    APPLE_MUSIC_SPECS.map(async (s) => {
      const html = await fetchText(s.url);
      const text = stripHtml(html);
      const indiv = matchPriceInRange(text, s.rx, s.min, s.max, s.opts);
      const fam = matchLargestInRange(text, s.rx, s.famMin, s.famMax, s.opts);
      return {
        region: s.region,
        tier: s.tier,
        currency: s.currency,
        amount: indiv ?? s.fallback,
        familyAmount: fam ?? s.famFallback,
        familySeats: 6,
        live: indiv !== null,
      };
    })
  );
  const mapped = results.map((r, i) =>
    r.status === 'fulfilled'
      ? r.value
      : {
          region: APPLE_MUSIC_SPECS[i].region,
          tier: APPLE_MUSIC_SPECS[i].tier,
          currency: APPLE_MUSIC_SPECS[i].currency,
          amount: APPLE_MUSIC_SPECS[i].fallback,
          familyAmount: APPLE_MUSIC_SPECS[i].famFallback,
          familySeats: 6,
          live: false,
        }
  );

  return mapped;
}

// ---- 5. Microsoft 365 (14 locales, Family 6 seats) ----
const M365_LIVE_SPECS = [
  { region: '中国大陆', tier: 'common', currency: 'CNY', locale: 'zh-cn', min: 25, max: 60, fallback: 39.80, famFallback: 49.80, rx: /[¥￥]\s*(\d+(?:\.\d{1,2})?)/g },
  { region: '香港', tier: 'common', currency: 'HKD', locale: 'zh-hk', min: 45, max: 90, fallback: 63.00, famFallback: 82.00, rx: /HK\$\s*(\d+(?:\.\d{1,2})?)/gi },
  { region: '美国', tier: 'common', currency: 'USD', locale: 'en-us', min: 5, max: 12, fallback: 9.99, famFallback: 12.99, rx: /\$\s*(\d+(?:\.\d{1,2})?)/g },
  { region: '日本', tier: 'common', currency: 'JPY', locale: 'ja-jp', min: 1000, max: 2500, fallback: 1490, famFallback: 2100, rx: /[¥￥]\s*([\d,]+)/g },
  { region: '英国', tier: 'common', currency: 'GBP', locale: 'en-gb', min: 5, max: 11, fallback: 8.49, famFallback: 10.49, rx: /£\s*(\d+(?:\.\d{1,2})?)/g },
  { region: '欧洲区', tier: 'common', currency: 'EUR', locale: 'de-de', min: 6, max: 13, fallback: 10.00, famFallback: 13.00, opts: { commaAsDecimal: true }, rx: /(\d+(?:[.,]\d{1,2})?)\s*€/g },
  { region: '印度', tier: 'low', currency: 'INR', locale: 'en-in', min: 350, max: 850, fallback: 489, famFallback: 619, rx: /₹\s*([\d,]+)/g },
  { region: '土耳其', tier: 'low', currency: 'TRY', locale: 'tr-tr', min: 150, max: 450, fallback: 259.99, famFallback: 329.99, opts: { commaAsDecimal: true }, rx: /(\d+(?:[.,]\d{1,2})?)\s*TL|(?:₺|TRY)\s*(\d+(?:[.,]\d{1,2})?)/gi },
  { region: '台湾', tier: 'common', currency: 'TWD', locale: 'zh-tw', min: 150, max: 480, fallback: 219, famFallback: 319, rx: /NT\$\s*([\d,]+)/gi },
  { region: '菲律宾', tier: 'low', currency: 'PHP', locale: 'en-ph', min: 220, max: 750, fallback: 349, famFallback: 469, rx: /(?:₱|PHP)\s*([\d,]+)/gi },
  { region: '马来西亚', tier: 'low', currency: 'MYR', locale: 'en-my', min: 15, max: 70, fallback: 27, famFallback: 36, rx: /RM\s*([\d.]+)/gi },
  { region: '巴西', tier: 'low', currency: 'BRL', locale: 'pt-br', min: 20, max: 85, fallback: 36, famFallback: 45, opts: { commaAsDecimal: true }, rx: /R\$\s*([\d,]+)/gi },
  { region: '尼日利亚', tier: 'low', currency: 'NGN', locale: 'en-ng', min: 3000, max: 22000, fallback: 6500, famFallback: 8900, rx: /(?:₦|NGN)\s*([\d,]+)/gi },
  { region: '印尼', tier: 'low', currency: 'IDR', locale: 'id-id', min: 60000, max: 210000, fallback: 95900, famFallback: 129900, opts: { dotAsThousands: true }, rx: /Rp\s*([\d.]+)/gi },
];

async function fetchMicrosoft365Quotes(fetchText) {
  const results = await Promise.allSettled(
    M365_LIVE_SPECS.map(async (s) => {
      const html = await fetchText(`https://www.microsoft.com/${s.locale}/microsoft-365/buy/compare-all-microsoft-365-products`);
      const text = stripHtml(html);
      // Skip navigation links and anchor to the regular price before any introductory discount.
      const personalSlice = text.match(/Microsoft 365 (?:Personal|个人版|個人版|Single|Bireysel)\s+(?=[^A-Za-z]{0,5}\d|RM|Rp|HK\$|NT\$|R\$|NGN|PHP).{0,65}/i)?.[0] || '';
      const familySlice = text.match(/Microsoft 365 (?:Family|家庭版|家用版|Aile)\s+(?=[^A-Za-z]{0,5}\d|RM|Rp|HK\$|NT\$|R\$|NGN|PHP).{0,65}/i)?.[0] || '';
      const indiv = matchPriceInRange(personalSlice, s.rx, s.min, s.max, s.opts);
      const fam = matchPriceInRange(familySlice, s.rx, (indiv ?? s.fallback) * 1.08, s.max * 1.8, s.opts);
      return {
        region: s.region,
        tier: s.tier,
        currency: s.currency,
        amount: indiv ?? s.fallback,
        familyAmount: fam ?? s.famFallback,
        familySeats: 6,
        live: indiv !== null,
      };
    })
  );
  const mapped = results.map((r, i) =>
    r.status === 'fulfilled'
      ? r.value
      : {
          region: M365_LIVE_SPECS[i].region,
          tier: M365_LIVE_SPECS[i].tier,
          currency: M365_LIVE_SPECS[i].currency,
          amount: M365_LIVE_SPECS[i].fallback,
          familyAmount: M365_LIVE_SPECS[i].famFallback,
          familySeats: 6,
          live: false,
        }

  );
  return mapped;
}

// ---- 6. Single-page SaaS Scrapers ----
async function fetchClaudeQuotes(fetchText) {
  let proMonthly = null;
  let proAnnual = null;
  let maxMonthly = null;
  try {
    const html = await fetchText('https://claude.com/pricing');
    const text = stripHtml(html);
    const mMonthly = text.match(/\$\s*(\d+(?:\.\d{1,2})?)\s*if\s+billed\s+monthly/i);
    if (mMonthly && Number(mMonthly[1]) >= 15 && Number(mMonthly[1]) <= 35) proMonthly = Number(mMonthly[1]);
    const mAnnual = text.match(/Pro[\s\S]{0,180}\$\s*(\d+(?:\.\d{1,2})?)\s*Per\s+month\s+with\s+annual/i);
    if (mAnnual && Number(mAnnual[1]) >= 10 && Number(mAnnual[1]) <= 25) proAnnual = Number(mAnnual[1]);
    const mMax = text.match(/Max[\s\S]{0,120}\$\s*(\d+(?:\.\d{1,2})?)\s*Per\s+month/i);
    if (mMax && Number(mMax[1]) >= 60 && Number(mMax[1]) <= 250) maxMonthly = Number(mMax[1]);
  } catch (_) {}

  return [
    { region: '美国 (月付)', tier: 'common', currency: 'USD', amount: proMonthly ?? 20.00, live: proMonthly !== null },
    { region: '美国 (年付折算)', tier: 'common', currency: 'USD', amount: proAnnual ?? 17.00, live: proAnnual !== null },
    { region: 'Max 月付 (官网)', tier: 'common', currency: 'USD', amount: maxMonthly ?? 100.00, live: maxMonthly !== null },
    { region: '香港', tier: 'common', currency: 'HKD', amount: 158.00, live: false },
    { region: '新加坡', tier: 'common', currency: 'SGD', amount: 27.98, live: false },
    { region: '日本', tier: 'common', currency: 'JPY', amount: 3000, live: false },
    { region: '英国', tier: 'common', currency: 'GBP', amount: 18.00, live: false },
    { region: '欧洲区', tier: 'common', currency: 'EUR', amount: 20.00, live: false },
    { region: '菲律宾', tier: 'low', currency: 'PHP', amount: 1150, live: false },
    { region: '马来西亚', tier: 'low', currency: 'MYR', amount: 89.90, live: false },
    { region: '印度', tier: 'low', currency: 'INR', amount: 1799, live: false },
    { region: '巴西', tier: 'low', currency: 'BRL', amount: 110.00, live: false },
  ];
}

function cursorQuote(plan, amount, live) {
  return { region: plan + ' (官网网页版)', tier: 'common', currency: 'USD', amount, live };
}

async function fetchCursorQuotes(fetchText) {
  const plans = new Map([['Pro', cursorQuote('Pro', 20, false)]]);
  try {
    // cursor.com can redirect to Grok. Never treat another product's plans as Cursor.
    const text = stripHtml(await fetchText('https://cursor.com/pricing'));
    if (/\bCursor\b/i.test(text) && !/\bGrok\b/i.test(text.slice(0, 180))) {
      for (const [, plan, raw] of text.matchAll(/\b(Pro\+?|Plus|Ultra)\s*(?:USD\s*)?\$\s*([\d.]+)\s*(?:\/|per)\s*(?:month|mo)\b/g)) {
        const amount = Number(raw);
        if (amount > 0 && amount <= 300) plans.set(plan, cursorQuote(plan, amount, true));
      }
    }
  } catch (_) {}
  return [...plans.values()];
}

async function fetchObsidianQuotes(fetchText) {
  let annual = null;
  let monthly = null;
  try {
    const html = await fetchText('https://obsidian.md/pricing');
    const text = stripHtml(html);
    const slice = text.match(/\bSync\s+\$[^$]{1,95}\$[^$]{1,95}/i)?.[0] || '';
    const mAnn = slice.match(/\$\s*(\d+(?:\.\d{1,2})?)\s*USD[^$]{0,60}billed\s+annually/i);
    if (mAnn && Number(mAnn[1]) >= 2 && Number(mAnn[1]) <= 12) annual = Number(mAnn[1]);
    const mMon = slice.match(/\$\s*(\d+(?:\.\d{1,2})?)\s*USD[^$]{0,60}billed\s+monthly/i);
    if (mMon && Number(mMon[1]) >= 3 && Number(mMon[1]) <= 15) monthly = Number(mMon[1]);
  } catch (_) {}

  return [
    { region: 'Sync 年付折算', tier: 'common', currency: 'USD', amount: annual ?? 4.00, live: annual !== null },
    { region: 'Sync 按月付费', tier: 'common', currency: 'USD', amount: monthly ?? 5.00, live: monthly !== null },
  ];
}

async function fetchCopilotQuotes(fetchText) {
  let pro = null;
  let proPlus = null;
  let business = null;
  try {
    const html = await fetchText('https://github.com/features/copilot/plans');
    const text = stripHtml(html);
    const mPro = text.match(/Pro\s+For\s+everyday[\s\S]{0,80}\$\s*(\d+(?:\.\d{1,2})?)\s*USD/i);
    if (mPro && Number(mPro[1]) >= 5 && Number(mPro[1]) <= 20) pro = Number(mPro[1]);
    const mPlus = text.match(/Pro\+\s+For\s+more[\s\S]{0,80}\$\s*(\d+(?:\.\d{1,2})?)\s*USD/i);
    if (mPlus && Number(mPlus[1]) >= 25 && Number(mPlus[1]) <= 60) proPlus = Number(mPlus[1]);
    const mBiz = text.match(/Business[\s\S]{0,80}\$\s*(\d+(?:\.\d{1,2})?)\s*USD/i);
    if (mBiz && Number(mBiz[1]) >= 15 && Number(mBiz[1]) <= 30) business = Number(mBiz[1]);
  } catch (_) {}

  return [
    { region: 'Pro 个人版 (美国)', tier: 'common', currency: 'USD', amount: pro ?? 10.00, live: pro !== null },
    { region: 'Business (美国)', tier: 'common', currency: 'USD', amount: business ?? 19.00, live: business !== null },
    { region: 'Pro+ 高级版 (美国)', tier: 'common', currency: 'USD', amount: proPlus ?? 39.00, live: proPlus !== null },
  ];
}

async function fetchOnePasswordQuotes(fetchText) {
  let indiv = null;
  let fam = null;
  let indivCad = null;
  let famCad = null;
  try {
    const html = await fetchText('https://1password.com/pricing');
    const mIndUsd = html.match(/Individual USD[^}]{0,120}"priceAnnual"\s*:\s*"\$(\d+(?:\.\d{1,2})?)"/i);
    if (mIndUsd) indiv = Number(mIndUsd[1]);
    const mFamUsd = html.match(/Families USD[^}]{0,120}"priceAnnual"\s*:\s*"\$(\d+(?:\.\d{1,2})?)"/i);
    if (mFamUsd) fam = Number(mFamUsd[1]);
    const mIndCad = html.match(/Individual CAD[^}]{0,120}"priceAnnual"\s*:\s*"\$(\d+(?:\.\d{1,2})?)"/i);
    if (mIndCad) indivCad = Number(mIndCad[1]);
    const mFamCad = html.match(/Families CAD[^}]{0,120}"priceAnnual"\s*:\s*"\$(\d+(?:\.\d{1,2})?)"/i);
    if (mFamCad) famCad = Number(mFamCad[1]);
  } catch (_) {}

  return [
    { region: '美国', tier: 'common', currency: 'USD', amount: indiv ?? 2.99, familyAmount: fam ?? 4.49, familySeats: 5, live: indiv !== null },
    { region: '加拿大', tier: 'common', currency: 'CAD', amount: indivCad ?? 3.56, familyAmount: famCad ?? 5.24, familySeats: 5, live: indivCad !== null },
    { region: '欧洲区', tier: 'common', currency: 'EUR', amount: 2.65, familyAmount: 4.75, familySeats: 5, live: false },
    { region: '英国', tier: 'common', currency: 'GBP', amount: 2.49, familyAmount: 4.25, familySeats: 5, live: false },
  ];
}

async function fetchNotionQuotes(fetchText) {
  let plusUsd = null;
  let bizUsd = null;
  let plusJpy = null;
  try {
    const html = await fetchText('https://www.notion.com/pricing');
    const text = stripHtml(html);
    const mUsd = text.match(/Plus\s+\$\s*(\d+(?:\.\d{1,2})?)\s*per/i);
    if (mUsd && Number(mUsd[1]) >= 6 && Number(mUsd[1]) <= 16) plusUsd = Number(mUsd[1]);
    const mBizUsd = text.match(/Business[^$]{0,35}\$\s*(\d+(?:\.\d{1,2})?)\s*per/i);
    if (mBizUsd && Number(mBizUsd[1]) >= 12 && Number(mBizUsd[1]) <= 30) bizUsd = Number(mBizUsd[1]);
    const mJpy = text.match(/Plus\s+¥\s*([\d,]+)\s*per/i);
    if (mJpy) plusJpy = parseLocalizedNumber(mJpy[1]);
  } catch (_) {}

  return [
    { region: '美国 (Plus)', tier: 'common', currency: 'USD', amount: plusUsd ?? 10.00, live: plusUsd !== null },
    { region: '美国 (Business)', tier: 'common', currency: 'USD', amount: bizUsd ?? 15.00, live: bizUsd !== null },
    { region: '日本 (Plus)', tier: 'common', currency: 'JPY', amount: plusJpy ?? 1650, live: plusJpy !== null },
    { region: '香港 (Plus)', tier: 'common', currency: 'HKD', amount: 78.00, live: false },
  ];
}

async function fetchDropboxQuotes(fetchText) {
  let plusUsd = null;
  let famUsd = null;
  let plusJpy = null;
  try {
    const html = await fetchText('https://www.dropbox.com/plans');
    const text = stripHtml(html);
    const mUsd = text.match(/Plus[^$]{0,120}\$\s*(\d+(?:\.\d{1,2})?)\s*\/\s*month/i);
    if (mUsd && Number(mUsd[1]) >= 7 && Number(mUsd[1]) <= 16) plusUsd = Number(mUsd[1]);
    const mFam = text.match(/Family[^$]{0,120}\$\s*(\d+(?:\.\d{1,2})?)\s*\/\s*month/i);
    if (mFam && Number(mFam[1]) >= 14 && Number(mFam[1]) <= 26) famUsd = Number(mFam[1]);
    const mJpy = text.match(/Plus[^¥]{0,120}¥\s*([\d,]+)\s*\/\s*month/i);
    if (mJpy) plusJpy = parseLocalizedNumber(mJpy[1]);
  } catch (_) {}

  return [
    { region: '美国', tier: 'common', currency: 'USD', amount: plusUsd ?? 9.99, familyAmount: famUsd ?? 16.99, familySeats: 6, live: plusUsd !== null },
    { region: '日本', tier: 'common', currency: 'JPY', amount: plusJpy ?? 1200, familyAmount: 2000, familySeats: 6, live: plusJpy !== null },
    { region: '欧洲区', tier: 'common', currency: 'EUR', amount: 9.99, familyAmount: 16.99, familySeats: 6, live: false },
    { region: '英国', tier: 'common', currency: 'GBP', amount: 7.99, familyAmount: 14.99, familySeats: 6, live: false },
  ];
}

// ---- Reference Catalogs (Multi-country + Family AA) ----
function getReferenceServices() {
  return {
    pw_chatgpt_plus: {
      id: 'pw_chatgpt_plus',
      sourceLabel: 'OpenAI 官网定价参考',
      primaryCurrency: 'USD',
      primaryAmount: 20.00,
      familySeats: 1,
      quotes: [
        { region: '美国', tier: 'common', currency: 'USD', amount: 20.00, live: false },
        { region: '日本', tier: 'common', currency: 'JPY', amount: 3000, live: false },
        { region: '香港', tier: 'common', currency: 'HKD', amount: 158.00, live: false },
        { region: '欧洲区', tier: 'common', currency: 'EUR', amount: 23.00, live: false },
        { region: '英国', tier: 'common', currency: 'GBP', amount: 20.00, live: false },
        { region: '新加坡', tier: 'common', currency: 'SGD', amount: 29.98, live: false },
        { region: '澳大利亚', tier: 'common', currency: 'AUD', amount: 30.00, live: false },
        { region: '菲律宾', tier: 'low', currency: 'PHP', amount: 1190, live: false },
        { region: '印度', tier: 'low', currency: 'INR', amount: 1999, live: false },
        { region: '巴西', tier: 'low', currency: 'BRL', amount: 109.90, live: false },
        { region: '越南', tier: 'low', currency: 'VND', amount: 529000, live: false },
        { region: '泰国', tier: 'low', currency: 'THB', amount: 699, live: false },
        { region: '印尼', tier: 'low', currency: 'IDR', amount: 319000, live: false },
        { region: '马来西亚', tier: 'low', currency: 'MYR', amount: 99.90, live: false },
        { region: '土耳其', tier: 'low', currency: 'TRY', amount: 799.99, live: false },
      ],
    },
    pw_chatgpt_go: {
      id: 'pw_chatgpt_go',
      sourceLabel: 'OpenAI 官网定价参考',
      primaryCurrency: 'USD',
      primaryAmount: 8.00,
      familySeats: 1,
      quotes: [
        { region: '美国', tier: 'common', currency: 'USD', amount: 8.00, live: false },
        { region: '香港', tier: 'common', currency: 'HKD', amount: 62.00, live: false },
        { region: '日本', tier: 'common', currency: 'JPY', amount: 1200, live: false },
        { region: '新加坡', tier: 'common', currency: 'SGD', amount: 11.00, live: false },
        { region: '英国', tier: 'common', currency: 'GBP', amount: 8.00, live: false },
        { region: '欧洲区', tier: 'common', currency: 'EUR', amount: 9.00, live: false },
        { region: '加拿大', tier: 'common', currency: 'CAD', amount: 11.00, live: false },
        { region: '澳大利亚', tier: 'common', currency: 'AUD', amount: 12.00, live: false },
        { region: '印度', tier: 'low', currency: 'INR', amount: 399, live: false },
        { region: '印尼', tier: 'low', currency: 'IDR', amount: 75000, live: false },
        { region: '菲律宾', tier: 'low', currency: 'PHP', amount: 499, live: false },
        { region: '越南', tier: 'low', currency: 'VND', amount: 132000, live: false },
        { region: '泰国', tier: 'low', currency: 'THB', amount: 259, live: false },
        { region: '马来西亚', tier: 'low', currency: 'MYR', amount: 38.99, live: false },
        { region: '巴西', tier: 'low', currency: 'BRL', amount: 39.90, live: false },
        { region: '土耳其', tier: 'low', currency: 'TRY', amount: 299, live: false },
      ],
    },
    pw_chatgpt_business: {
      id: 'pw_chatgpt_business',
      sourceLabel: 'OpenAI Business 官方定价 ($25/月 或年付 $20/月)',
      primaryCurrency: 'USD',
      primaryAmount: 25.00,
      familySeats: 2,
      quotes: [
        { region: '美国', tier: 'common', currency: 'USD', amount: 25.00, familyAmount: 50.00, familySeats: 2, live: false },
        { region: '香港', tier: 'common', currency: 'HKD', amount: 195.00, familyAmount: 390.00, familySeats: 2, live: false },
        { region: '台湾', tier: 'common', currency: 'TWD', amount: 790, familyAmount: 1580, familySeats: 2, live: false },
        { region: '日本', tier: 'common', currency: 'JPY', amount: 3750, familyAmount: 7500, familySeats: 2, live: false },
        { region: '韩国', tier: 'common', currency: 'KRW', amount: 35000, familyAmount: 70000, familySeats: 2, live: false },
        { region: '新加坡', tier: 'common', currency: 'SGD', amount: 34.00, familyAmount: 68.00, familySeats: 2, live: false },
        { region: '英国', tier: 'common', currency: 'GBP', amount: 23.00, familyAmount: 46.00, familySeats: 2, live: false },
        { region: '欧洲区', tier: 'common', currency: 'EUR', amount: 28.00, familyAmount: 56.00, familySeats: 2, live: false },
        { region: '加拿大', tier: 'common', currency: 'CAD', amount: 34.00, familyAmount: 68.00, familySeats: 2, live: false },
        { region: '澳大利亚', tier: 'common', currency: 'AUD', amount: 38.00, familyAmount: 76.00, familySeats: 2, live: false },
        { region: '印度', tier: 'low', currency: 'INR', amount: 2099, familyAmount: 4198, familySeats: 2, live: false },
        { region: '巴西', tier: 'low', currency: 'BRL', amount: 135.00, familyAmount: 270.00, familySeats: 2, live: false },
        { region: '菲律宾', tier: 'low', currency: 'PHP', amount: 1450, familyAmount: 2900, familySeats: 2, live: false },
        { region: '越南', tier: 'low', currency: 'VND', amount: 640000, familyAmount: 1280000, familySeats: 2, live: false },
        { region: '泰国', tier: 'low', currency: 'THB', amount: 850, familyAmount: 1700, familySeats: 2, live: false },
        { region: '印尼', tier: 'low', currency: 'IDR', amount: 399000, familyAmount: 798000, familySeats: 2, live: false },
        { region: '马来西亚', tier: 'low', currency: 'MYR', amount: 112.00, familyAmount: 224.00, familySeats: 2, live: false },
        { region: '土耳其', tier: 'low', currency: 'TRY', amount: 899, familyAmount: 1798, familySeats: 2, live: false },
      ],
    },
    pw_youtube: {
      id: 'pw_youtube',
      sourceLabel: 'YouTube 官网定价参考',
      primaryCurrency: 'USD',
      primaryAmount: 13.99,
      familySeats: 6,
      quotes: [
        { region: '香港', tier: 'common', currency: 'HKD', amount: 78.00, familyAmount: 138.00, familySeats: 6, live: false },
        { region: '台湾', tier: 'common', currency: 'TWD', amount: 199, familyAmount: 479, familySeats: 6, live: false },
        { region: '日本', tier: 'common', currency: 'JPY', amount: 1280, familyAmount: 2280, familySeats: 6, live: false },
        { region: '美国', tier: 'common', currency: 'USD', amount: 13.99, familyAmount: 22.99, familySeats: 6, live: false },
        { region: '韩国', tier: 'common', currency: 'KRW', amount: 14900, familyAmount: 14900, familySeats: 1, live: false },
        { region: '新加坡', tier: 'common', currency: 'SGD', amount: 11.98, familyAmount: 23.98, familySeats: 6, live: false },
        { region: '英国', tier: 'common', currency: 'GBP', amount: 12.99, familyAmount: 19.99, familySeats: 6, live: false },
        { region: '欧洲区', tier: 'common', currency: 'EUR', amount: 12.99, familyAmount: 23.99, familySeats: 6, live: false },
        { region: '尼日利亚', tier: 'low', currency: 'NGN', amount: 1700, familyAmount: 2800, familySeats: 6, live: false },
        { region: '阿根廷', tier: 'low', currency: 'ARS', amount: 3899, familyAmount: 6999, familySeats: 6, live: false },
        { region: '土耳其', tier: 'low', currency: 'TRY', amount: 79.99, familyAmount: 159.99, familySeats: 6, live: false },
        { region: '印度', tier: 'low', currency: 'INR', amount: 149, familyAmount: 299, familySeats: 6, live: false },
        { region: '乌克兰', tier: 'low', currency: 'UAH', amount: 99, familyAmount: 149, familySeats: 6, live: false },
        { region: '巴基斯坦', tier: 'low', currency: 'PKR', amount: 479, familyAmount: 899, familySeats: 6, live: false },
        { region: '菲律宾', tier: 'low', currency: 'PHP', amount: 189, familyAmount: 379, familySeats: 6, live: false },
        { region: '埃及', tier: 'low', currency: 'EGP', amount: 89.99, familyAmount: 149.99, familySeats: 6, live: false },
        { region: '印尼', tier: 'low', currency: 'IDR', amount: 69000, familyAmount: 139000, familySeats: 6, live: false },
        { region: '马来西亚', tier: 'low', currency: 'MYR', amount: 20.90, familyAmount: 41.90, familySeats: 6, live: false },
        { region: '泰国', tier: 'low', currency: 'THB', amount: 179, familyAmount: 359, familySeats: 6, live: false },
        { region: '越南', tier: 'low', currency: 'VND', amount: 79000, familyAmount: 149000, familySeats: 6, live: false },
        { region: '巴西', tier: 'low', currency: 'BRL', amount: 26.90, familyAmount: 53.90, familySeats: 6, live: false },
        { region: '南非', tier: 'low', currency: 'ZAR', amount: 71.99, familyAmount: 109.99, familySeats: 6, live: false },
        { region: '哥伦比亚', tier: 'low', currency: 'COP', amount: 20900, familyAmount: 41900, familySeats: 6, live: false },
      ],
    },
    pw_google_ai: {
      id: 'pw_google_ai',
      sourceLabel: 'Google One 官网参考',
      primaryCurrency: 'USD',
      primaryAmount: 19.99,
      familySeats: 6,
      quotes: [
        { region: '美国', tier: 'common', currency: 'USD', amount: 19.99, familyAmount: 19.99, familySeats: 6, live: false },
        { region: '香港', tier: 'common', currency: 'HKD', amount: 158.00, familyAmount: 158.00, familySeats: 6, live: false },
        { region: '台湾', tier: 'common', currency: 'TWD', amount: 650, familyAmount: 650, familySeats: 6, live: false },
        { region: '日本', tier: 'common', currency: 'JPY', amount: 2900, familyAmount: 2900, familySeats: 6, live: false },
        { region: '英国', tier: 'common', currency: 'GBP', amount: 18.99, familyAmount: 18.99, familySeats: 6, live: false },
        { region: '欧洲区', tier: 'common', currency: 'EUR', amount: 21.99, familyAmount: 21.99, familySeats: 6, live: false },
        { region: '土耳其', tier: 'low', currency: 'TRY', amount: 719.99, familyAmount: 719.99, familySeats: 6, live: false },
        { region: '尼日利亚', tier: 'low', currency: 'NGN', amount: 28500, familyAmount: 28500, familySeats: 6, live: false },
        { region: '印度', tier: 'low', currency: 'INR', amount: 1950, familyAmount: 1950, familySeats: 6, live: false },
        { region: '菲律宾', tier: 'low', currency: 'PHP', amount: 1100, familyAmount: 1100, familySeats: 6, live: false },
        { region: '印尼', tier: 'low', currency: 'IDR', amount: 309000, familyAmount: 309000, familySeats: 6, live: false },
        { region: '马来西亚', tier: 'low', currency: 'MYR', amount: 97.99, familyAmount: 97.99, familySeats: 6, live: false },
        { region: '泰国', tier: 'low', currency: 'THB', amount: 750, familyAmount: 750, familySeats: 6, live: false },
        { region: '巴西', tier: 'low', currency: 'BRL', amount: 96.99, familyAmount: 96.99, familySeats: 6, live: false },
      ],
    },
    pw_disney_plus: {
      id: 'pw_disney_plus',
      sourceLabel: 'Disney+ 官网参考',
      primaryCurrency: 'USD',
      primaryAmount: 15.99,
      familySeats: 4,
      quotes: [
        { region: '香港', tier: 'common', currency: 'HKD', amount: 98.00, familyAmount: 98.00, familySeats: 4, live: false },
        { region: '台湾', tier: 'common', currency: 'TWD', amount: 320, familyAmount: 320, familySeats: 4, live: false },
        { region: '美国', tier: 'common', currency: 'USD', amount: 15.99, familyAmount: 15.99, familySeats: 4, live: false },
        { region: '日本', tier: 'common', currency: 'JPY', amount: 1320, familyAmount: 1320, familySeats: 4, live: false },
        { region: '韩国', tier: 'common', currency: 'KRW', amount: 13900, familyAmount: 13900, familySeats: 4, live: false },
        { region: '新加坡', tier: 'common', currency: 'SGD', amount: 15.98, familyAmount: 15.98, familySeats: 4, live: false },
        { region: '英国', tier: 'common', currency: 'GBP', amount: 12.99, familyAmount: 12.99, familySeats: 4, live: false },
        { region: '欧洲区', tier: 'common', currency: 'EUR', amount: 13.99, familyAmount: 13.99, familySeats: 4, live: false },
        { region: '土耳其', tier: 'low', currency: 'TRY', amount: 349.90, familyAmount: 349.90, familySeats: 4, live: false },
        { region: '菲律宾', tier: 'low', currency: 'PHP', amount: 519, familyAmount: 519, familySeats: 4, live: false },
        { region: '泰国', tier: 'low', currency: 'THB', amount: 289, familyAmount: 289, familySeats: 4, live: false },
        { region: '巴西', tier: 'low', currency: 'BRL', amount: 62.90, familyAmount: 62.90, familySeats: 4, live: false },
      ],
    },
  };
}

const SERVICE_ORDER = [
  'pw_chatgpt_plus', 'pw_chatgpt_go', 'pw_chatgpt_business', 'pw_claude', 'pw_spotify', 'pw_apple_music',
  'pw_youtube', 'pw_netflix', 'pw_disney_plus', 'pw_icloud',
  'pw_google_ai', 'pw_microsoft_365', 'pw_cursor', 'pw_copilot',
  'pw_obsidian', 'pw_onepassword', 'pw_notion', 'pw_dropbox',
];

const BASELINE_HISTORY = {
  pw_chatgpt_plus: [{ date: '2026-01-15', price: 20.0, note: 'Plus 官网网页价' }, { date: '2026-07-01', price: 20.0, note: 'Q3 网页稳定价' }],
  pw_chatgpt_go: [{ date: '2026-01-20', price: 8.0, note: 'Go 档上线官网定价' }, { date: '2026-08-01', price: 8.0, note: 'Go 入门月费稳定价' }],
  pw_chatgpt_business: [{ date: '2026-01-15', price: 25.0, note: 'Business 月付单席 $25' }, { date: '2026-08-01', price: 25.0, note: 'Business 标准席位 (年付 $20/月)' }],
  pw_claude: [{ date: '2026-01-15', price: 20.0, note: 'Claude Pro 网页月费' }, { date: '2026-09-01', price: 20.0, note: 'Anthropic 官网定价' }],
  pw_spotify: [{ date: '2026-01-10', price: 11.99, note: 'US Individual 网页价' }, { date: '2026-08-15', price: 12.99, note: '北美上调至 $12.99' }],
  pw_apple_music: [{ date: '2026-01-10', price: 11.00, note: '国区个人月费' }, { date: '2026-09-01', price: 12.00, note: '国区标准月费' }],
  pw_youtube: [{ date: '2026-01-15', price: 13.99, note: 'US 网页版直购价' }, { date: '2026-10-01', price: 13.99, note: 'YouTube Web 常规月费' }],
  pw_netflix: [{ date: '2026-01-20', price: 22.99, note: 'US 4K Premium 调价前' }, { date: '2026-09-20', price: 26.99, note: 'US 4K Premium 官网标准价' }],
  pw_disney_plus: [{ date: '2026-01-15', price: 13.99, note: 'US Premium 调价前' }, { date: '2026-10-01', price: 15.99, note: 'Premium 官网标准价' }],
  pw_icloud: [{ date: '2026-01-10', price: 21.0, note: '国区 200GB 官网标准价' }, { date: '2026-10-15', price: 21.0, note: '200GB 月费基准' }],
  pw_google_ai: [{ date: '2026-02-01', price: 19.99, note: 'Google One AI Pro 2TB' }, { date: '2026-07-01', price: 19.99, note: '网页标准月费' }],
  pw_microsoft_365: [{ date: '2026-01-15', price: 39.80, note: '国区个人月费' }, { date: '2026-08-01', price: 39.80, note: '官网标准订阅价' }],
  pw_cursor: [{ date: '2026-01-10', price: 20.0, note: 'Cursor Pro 官网月费' }, { date: '2026-06-10', price: 20.0, note: '官方统一定价' }],
  pw_copilot: [{ date: '2026-01-10', price: 10.0, note: 'GitHub Copilot Pro 月费' }, { date: '2026-09-01', price: 10.0, note: '官网个人订阅价' }],
  pw_obsidian: [{ date: '2026-01-10', price: 8.0, note: 'Obsidian Sync 旧档月付' }, { date: '2026-05-01', price: 4.0, note: '新增 Sync 年付 $4/月' }],
  pw_onepassword: [{ date: '2026-01-15', price: 2.99, note: 'Individual 年付折算' }, { date: '2026-09-15', price: 2.99, note: '官网标准月均价' }],
  pw_notion: [{ date: '2026-01-15', price: 10.0, note: 'Plus 年付折算价' }, { date: '2026-09-15', price: 10.0, note: '官网标准定价' }],
  pw_dropbox: [{ date: '2026-01-15', price: 9.99, note: 'Plus 2TB 年付折算' }, { date: '2026-09-15', price: 9.99, note: '官网个人标准价' }],
};

// Static fallback catalog for batches not yet stored in KV
function getFallbackCatalog() {
  const refs = getReferenceServices();
  return [
    refs.pw_chatgpt_plus,
    refs.pw_chatgpt_go,
    refs.pw_chatgpt_business,
    { id: 'pw_claude', sourceLabel: 'Anthropic 官网网页版', primaryCurrency: 'USD', primaryAmount: 20.00, familySeats: 1, quotes: [
      { region: '美国 (月付)', tier: 'common', currency: 'USD', amount: 20.00, live: false },
      { region: '美国 (年付折算)', tier: 'common', currency: 'USD', amount: 17.00, live: false },
      { region: '菲律宾', tier: 'low', currency: 'PHP', amount: 1150, live: false },
      { region: '印度', tier: 'low', currency: 'INR', amount: 1799, live: false },
    ]},
    { id: 'pw_spotify', sourceLabel: 'Spotify 官网网页版', primaryCurrency: 'USD', primaryAmount: 12.99, familySeats: 6,
      quotes: SPOTIFY_SPECS.map((s) => ({ region: s.region, tier: s.tier, currency: s.currency, amount: s.fallback, familyAmount: s.familyFallback, familySeats: 6, live: false })) },
    { id: 'pw_apple_music', sourceLabel: 'Apple Music 官网网页版', primaryCurrency: 'CNY', primaryAmount: 12.00, familySeats: 6,
      quotes: APPLE_MUSIC_SPECS.map((s) => ({ region: s.region, tier: s.tier, currency: s.currency, amount: s.fallback, familyAmount: s.famFallback, familySeats: 6, live: false })) },
    refs.pw_youtube,
    { id: 'pw_netflix', sourceLabel: 'Netflix 官网帮助中心', primaryCurrency: 'USD', primaryAmount: 26.99, familySeats: 4,
      quotes: NETFLIX_SPECS.map((s) => ({ region: s.region, tier: s.tier, currency: s.currency, amount: s.fallback, familyAmount: s.fallback, familySeats: 4, live: false })) },
    refs.pw_disney_plus,
    { id: 'pw_icloud', sourceLabel: 'Apple 全球网页定价', primaryCurrency: 'CNY', primaryAmount: 21.00, familySeats: 6,
      quotes: ICLOUD_SPECS.map((s) => ({ region: s.region, tier: s.tier, currency: s.currency, amount: s.fallback, familyAmount: s.familyFallback, familySeats: 6, live: false })) },
    refs.pw_google_ai,
    { id: 'pw_microsoft_365', sourceLabel: 'Microsoft 365 官网网页版', primaryCurrency: 'CNY', primaryAmount: 39.80, familySeats: 6,
      quotes: M365_LIVE_SPECS.map((s) => ({ region: s.region, tier: s.tier, currency: s.currency, amount: s.fallback, familyAmount: s.famFallback, familySeats: 6, live: false })) },
    { id: 'pw_cursor', sourceLabel: 'Cursor 官网网页版', primaryCurrency: 'USD', primaryAmount: 20.00, familySeats: 1, quotes: [
      cursorQuote('Pro', 20, false),
    ]},
    { id: 'pw_copilot', sourceLabel: 'GitHub 官网定价页', primaryCurrency: 'USD', primaryAmount: 10.00, familySeats: 1, quotes: [
      { region: 'Pro 个人版 (美国)', tier: 'common', currency: 'USD', amount: 10.00, live: false },
      { region: 'Pro+ 高级版 (美国)', tier: 'common', currency: 'USD', amount: 39.00, live: false },
    ]},
    { id: 'pw_obsidian', sourceLabel: 'Obsidian 官网网页版', primaryCurrency: 'USD', primaryAmount: 4.00, familySeats: 1, quotes: [
      { region: 'Sync 年付折算', tier: 'common', currency: 'USD', amount: 4.00, live: false },
      { region: 'Sync 按月付费', tier: 'common', currency: 'USD', amount: 5.00, live: false },
    ]},
    { id: 'pw_onepassword', sourceLabel: '1Password 官网网页版', primaryCurrency: 'USD', primaryAmount: 2.99, familySeats: 5, quotes: [
      { region: '美国', tier: 'common', currency: 'USD', amount: 2.99, familyAmount: 4.49, familySeats: 5, live: false },
    ]},
    { id: 'pw_notion', sourceLabel: 'Notion 官网网页版', primaryCurrency: 'USD', primaryAmount: 10.00, familySeats: 1, quotes: [
      { region: '美国 (Plus)', tier: 'common', currency: 'USD', amount: 10.00, live: false },
    ]},
    { id: 'pw_dropbox', sourceLabel: 'Dropbox 官网网页版', primaryCurrency: 'USD', primaryAmount: 9.99, familySeats: 6, quotes: [
      { region: '美国', tier: 'common', currency: 'USD', amount: 9.99, familyAmount: 16.99, familySeats: 6, live: false },
    ]},
  ];
}

const AI_PLANS = {
  chatgpt_go: 'gpt-go', chatgpt_plus: 'gpt-plus', claude: 'claude-pro', google_ai: 'gemini-pro',
};
const GEO_PLANS = {
  youtube: 'youtube-premium', chatgpt_plus: 'chatgpt-plus', disney_plus: 'disney-plus',
  google_ai: 'gemini-advanced', spotify: 'spotify', netflix: 'netflix',
  apple_music: 'apple-music', onepassword: '1password',
};
const LAND_PLANS = {
  chatgpt_plus: 'chatgpt/plus', youtube: 'youtube_premium/individual',
  disney_plus: 'disney_plus/standard', dropbox: 'dropbox/plus_monthly',
};

const REGIONAL_PLANS = {
  youtube: ['YouTube Premium', 'Individual'], spotify: ['Spotify', 'Individual'],
  apple_music: ['Apple Music', 'Individual'], disney_plus: ['Disney+', 'Standard'],
  netflix: ['Netflix', 'Premium'],
};
const RETAIL_PLANS = {
  chatgpt_plus: 'ChatGPT Plus', claude: 'Claude Pro', youtube: 'YouTube Premium',
  spotify: 'Spotify Premium', microsoft_365: 'Microsoft 365 Personal',
};

// Only accept matching plans and local prices. Generic comparison sites may have
// no usable table (e.g. a currency calculator or a page of promotional deals).
const AUX_SOURCE_POOL = [
  { key: 'aiprice', label: 'AI价网 (aiprice.club)', plans: AI_PLANS,
    url: 'https://raw.githubusercontent.com/AIprice-club/aiprice/main/data/official-price.json', link: 'https://aiprice.club/' },
  { key: 'geopriced', label: 'Geopriced', plans: GEO_PLANS, url: 'https://geopriced.com/service/' },
  { key: 'subscriptionland', label: 'Subscription Land', plans: LAND_PLANS, url: 'https://subscriptionland.com/services/' },
  { key: 'subpricing', label: 'Subpricing', plans: REGIONAL_PLANS, url: 'https://subpricing.com/' },
  { key: 'evendeals', label: 'Evendeals', plans: REGIONAL_PLANS, url: 'https://www.evendeals.com/' },
  { key: 'converterhub', label: 'Converterhub', plans: REGIONAL_PLANS, url: 'https://converterhub.io/', alternate: 'https://converterhub.com/' },
  { key: 'subsaver', label: 'Subsaver', plans: RETAIL_PLANS, url: 'https://subsaver.click/' },
  { key: 'appindex', label: 'Global App Store Price Index', plans: { spotify: 'spotify', apple_music: 'apple-music' },
    url: 'https://raw.githubusercontent.com/Asyka037/Global-App-Store-Price-Index/main/data/app-price-index_OpenTheRank.json',
    link: 'https://opentherank.com/open-data/app-price-index/' },
  { key: 'plantrack', label: 'PlanTrack', plans: { cursor: 'cursor-pro', claude: 'claude-pro', chatgpt_plus: 'chatgpt-plus' },
    url: 'https://raw.githubusercontent.com/limitcool/plantrack/main/data/platforms.json' },
  { key: 'youfundceo', label: 'YouFundCEO', plans: REGIONAL_PLANS, url: 'https://youfundceo.lol/' },
];
const SOURCE_LABELS = { official: '官网直抓', ...Object.fromEntries(AUX_SOURCE_POOL.map(s => [s.key, s.label])) };

// Germany represents the euro area, as on the direct pricing pages.
const MARKETS = Object.fromEntries([
  ['cn', '中国大陆', 'CNY', 'China'], ['hk', '香港', 'HKD', 'Hong Kong'],
  ['tw', '台湾', 'TWD', 'Taiwan'], ['us', '美国', 'USD', 'United States'],
  ['jp', '日本', 'JPY', 'Japan'], ['kr', '韩国', 'KRW', 'South Korea'],
  ['sg', '新加坡', 'SGD', 'Singapore'], ['gb', '英国', 'GBP', 'United Kingdom'],
  ['de', '欧洲区', 'EUR', 'Germany'], ['ca', '加拿大', 'CAD', 'Canada'],
  ['au', '澳大利亚', 'AUD', 'Australia'], ['tr', '土耳其', 'TRY', 'Turkey'],
  ['ng', '尼日利亚', 'NGN', 'Nigeria'], ['in', '印度', 'INR', 'India'],
  ['ar', '阿根廷', 'ARS', 'Argentina'], ['ua', '乌克兰', 'UAH', 'Ukraine'],
  ['br', '巴西', 'BRL', 'Brazil'], ['pk', '巴基斯坦', 'PKR', 'Pakistan'],
  ['ph', '菲律宾', 'PHP', 'Philippines'], ['eg', '埃及', 'EGP', 'Egypt'],
  ['id', '印尼', 'IDR', 'Indonesia'], ['my', '马来西亚', 'MYR', 'Malaysia'],
  ['th', '泰国', 'THB', 'Thailand'], ['vn', '越南', 'VND', 'Vietnam'],
  ['za', '南非', 'ZAR', 'South Africa'], ['co', '哥伦比亚', 'COP', 'Colombia'],
].map(([cc, region, currency, name], i) => [cc, { region, currency, name, tier: i < 11 ? 'common' : 'low' }]));

function parseFeed(html, service, source) {
  const prices = new Map();
  function add(cc, amount, currency) {
    const market = MARKETS[cc];
    if (!market?.region || !SUPPORTED_CURRENCIES.includes(currency) || !Number.isFinite(amount) || !(amount > 0 && amount < 1e8)) return;
    prices.set(cc, { region: market.region, tier: market.tier, currency, amount, source, live: true });
  }
  for (const [row] of html.matchAll(/<tr\b[^>]*>[\s\S]*?<\/tr>/gi)) {
    const cells = Array.from(row.matchAll(/<td\b[^>]*>([\s\S]*?)<\/td>/gi), m => stripHtml(m[1]).trim());
    if (!cells.length) continue;
    if (source === 'aiprice') {
      if (!row.includes('data-channel="web"')) continue;
      const amount = Number(row.match(/data-sort-price="([\d.]+)"/)?.[1]);
      const currency = cells[3]?.match(/\b[A-Z]{3}\b/)?.[0];
      // A single web price may cover a group of countries.
      for (const cc of (row.match(/data-search="([^"]+)"/)?.[1] || '').split(/\s+/)) add(cc, amount, currency);
    } else if (source === 'subscriptionland') {
      const cc = row.match(/data-country-row="([A-Z]{2})"/)?.[1].toLowerCase();
      const local = cells.join(' ').match(/\(\s*([\d,.]+)\s+([A-Z]{3})\s*\)/);
      if (local) add(cc, parseLocalizedNumber(local[1]), local[2]);
    } else if (source === 'subsaver') {
      if (cells[0] === RETAIL_PLANS[service] && /Retail Price/i.test(html)) {
        add('us', Number(cells[1]?.match(/^\$([\d.]+)$/)?.[1]), 'USD');
      }
    } else if (source !== 'geopriced') {
      const [name, plan] = REGIONAL_PLANS[service];
      if (cells[0] !== name || cells[2] !== plan || !/Local Price/i.test(html)) continue;
      const cc = Object.keys(MARKETS).find(code => MARKETS[code].name === cells[1]);
      const raw = cells[3]?.match(/[\d,]+(?:\.\d+)?/);
      if (cc && raw) add(cc, parseLocalizedNumber(raw[0]), MARKETS[cc].currency);
    } else {
      const country = cells[1]?.replace(/^[^A-Za-z]+/, '').replace(/\s+(Cheapest|Most Expensive).*$/i, '').trim();
      const cc = Object.keys(MARKETS).find(code => MARKETS[code].name === country);
      const raw = cells[2]?.match(/[\d,]+(?:\.\d+)?/);
      if (cc && raw) add(cc, parseLocalizedNumber(raw[0]), MARKETS[cc].currency);
    }
  }
  if (source === 'geopriced') {
    // The visible Netflix table defaults to Standard. Use only Premium for 4K.
    const plan = service === 'netflix' ? 'premium' : service === 'disney_plus' ? 'standard' : 'individual';
    if (service === 'netflix') prices.clear();
    const data = html.replace(/\\"/g, '"');
    for (const [, type, label, rows] of data.matchAll(/"planType":"([^"]+)","planLabel":"([^"]+)","prices":(\[[^\]]*\])/g)) {
      if (type !== plan || /annual/i.test(label)) continue;
      for (const p of JSON.parse(rows)) {
        if (p.period === 'monthly') add(p.countryCode.toLowerCase(), p.localPrice, p.localCurrency);
      }
    }
  }
  return [...prices.values()];
}

function quoteRegion(id, price) {
  return id === 'pw_claude' && price.region === '美国' ? '美国 (月付)' : price.region;
}

function canApply(item, price) {
  const region = quoteRegion(item.id, price);
  const old = item.quotes.find(q => q.region === region);
  return !old || (!old.live && old.currency === price.currency);
}

async function readCandidate(site, service, read) {
  const { key, url, plans } = site;
  const plan = plans[service];
  if (key === 'aiprice') {
    const detail = 'https://aiprice.club/official-price/' + plan;
    const [summary, html] = await Promise.all([read(url), read(detail)]);
    const quotes = parseFeed(html, service, key);
    let row;
    try { row = JSON.parse(summary).items.find(p => p.url === detail); } catch (_) {}
    const usd = Number(row?.us_price?.match(/^\$([\d.]+)/)?.[1]);
    if (usd > 0 && usd < 1000 && !quotes.some(q => q.region === '美国')) {
      quotes.push({ region: '美国', tier: 'common', currency: 'USD', amount: usd });
    }
    return quotes;
  }
  if (key === 'plantrack') {
    const rows = JSON.parse(await read(url));
    const tiers = { 'cursor-pro': 'Pro', 'cursor-plus': 'Plus', 'cursor-pro-plus': 'Pro+' };
    return rows.filter(p => (service === 'cursor' ? Object.hasOwn(tiers, p.id) : p.id === plan) &&
      p.status !== 'deprecated' && p.priceCurrency === 'USD' && Number.isFinite(p.priceValue) &&
      p.priceValue > 0 && p.priceValue <= 300 && /\/月|\/mo/i.test(p.priceDisplay))
      .map(p => service === 'cursor' ? cursorQuote(tiers[p.id], p.priceValue, true) :
        { region: '美国', tier: 'common', currency: 'USD', amount: p.priceValue });
  }
  if (key === 'appindex') {
    const quotes = [];
    for (const p of JSON.parse(await read(url)).prices) {
      if (p.product_slug !== plan || p.plan !== 'Individual' || p.period !== 'month' || p.source !== 'vendor_website') continue;
      const market = MARKETS[p.country_code.toLowerCase()];
      const amount = parseLocalizedNumber(p.price_local.match(/[\d,.]+/)?.[0]);
      if (market?.currency === p.currency && amount > 0 && amount < 1e8) {
        quotes.push({ region: market.region, tier: market.tier, currency: p.currency, amount, checkedAt: p.checked_at });
      }
    }
    return quotes;
  }
  const path = key === 'geopriced' ? plan : key === 'subscriptionland' ? plan + '/USD' : '';
  const quotes = parseFeed(await read(url + path), service, key);
  if (!quotes.length && site.alternate) return parseFeed(await read(site.alternate), service, key);
  return quotes;
}

async function collectAux(fetchText, env, items, batch) {
  const requests = new Map();
  function read(url) {
    if (!requests.has(url)) requests.set(url, fetchText(url, 5500).catch(() => ''));
    return requests.get(url);
  }
  let previous = [];
  try {
    const stored = await env?.PRICE_HISTORY?.get(KV_BATCH_PREFIX + batch + KV_BATCH_SUFFIX, { type: 'json' });
    previous = stored?.find(i => i.feeds)?.feeds || [];
  } catch (_) {}

  // Run services concurrently, but only advance one service after its candidate fails.
  const feeds = await Promise.all(items.map(async item => {
    if (!item.quotes.some(q => !q.live)) return;
    const service = item.id.slice(3);
    for (const site of AUX_SOURCE_POOL) {
      if (!site.plans[service]) continue;
      try {
        const quotes = await readCandidate(site, service, read);
        if (quotes.some(q => canApply(item, q))) {
          return { id: item.id, source: site.key, fetchedAt: Date.now(), quotes };
        }
      } catch (_) { /* Invalid dataset. Try the next applicable source. */ }
    }
    return previous.find(f => f.id === item.id && Date.now() - f.fetchedAt < 86400000 &&
      f.quotes.some(q => canApply(item, q)));
  }));
  return feeds.filter(Boolean);
}

function applySources(items, feeds) {
  for (const item of items) {
    for (const q of item.quotes) q.source = q.live ? 'official' : 'ref';
    // Preserve plan-specific labels, and never replace a live price or mix currencies.
    const feed = item.quotes.some(q => !q.live) && feeds.find(f => f.id === item.id &&
      Date.now() - f.fetchedAt < 86400000 && f.quotes.some(q => canApply(item, q)));
    if (feed) {
      for (const price of feed.quotes) {
        if (!canApply(item, price)) continue;
        const region = quoteRegion(item.id, price);
        const old = item.quotes.find(q => q.region === region);
        const q = old || { region };
        Object.assign(q, price, { region, live: true, source: feed.source, fetchedAt: feed.fetchedAt });
        if (['pw_google_ai', 'pw_netflix', 'pw_disney_plus'].includes(item.id)) {
          q.familyAmount = q.amount;
          q.familySeats = item.familySeats;
        }
        if (!old) item.quotes.push(q);
        if ((price.region === '美国' || (item.id === 'pw_cursor' && region.startsWith('Pro '))) && item.primaryCurrency === 'USD') item.primaryAmount = q.amount;
      }
    }
    item.sourcesUsed = Object.keys(SOURCE_LABELS).filter(s => item.quotes.some(q => q.source === s)).map(s => SOURCE_LABELS[s]);
    if (item.quotes.some(q => q.live && q.source !== 'official')) item.sourceLabel = item.sourcesUsed.join(' · ');
  }
  return items;
}


async function collectBatch(batchIndex, env) {
  // Reserve a single PlanTrack request in batch 0, even during a redirect storm.
  const fetchText = priceFetcher(batchIndex === 0 ? 32 : 33);
  if (batchIndex === 0) {
    const [spotifyQ, claudeQ, cursorQ, obsidianQ, copilotQ, onepwQ, notionQ, dropboxQ] = await Promise.all([
      fetchSpotifyQuotes(fetchText),
      fetchClaudeQuotes(fetchText),
      fetchCursorQuotes(fetchText),
      fetchObsidianQuotes(fetchText),
      fetchCopilotQuotes(fetchText),
      fetchOnePasswordQuotes(fetchText),
      fetchNotionQuotes(fetchText),
      fetchDropboxQuotes(fetchText),
    ]);
    const cursor = { id: 'pw_cursor', sourceLabel: 'Cursor 官网网页版', primaryCurrency: 'USD',
      primaryAmount: cursorQ[0].amount, familySeats: 1, quotes: cursorQ };
    const feeds = await collectAux(priceFetcher(1), env, [cursor], 0);
    return [
      { id: 'pw_spotify', sourceLabel: 'Spotify 官网网页版', primaryCurrency: 'USD',
        primaryAmount: (spotifyQ.find((q) => q.region === '美国') || {}).amount ?? 12.99, familySeats: 6, quotes: spotifyQ },
      { id: 'pw_claude', sourceLabel: 'Anthropic 官网网页版', primaryCurrency: 'USD',
        primaryAmount: (claudeQ.find((q) => q.region === '美国 (月付)') || {}).amount ?? 20.00, familySeats: 1, quotes: claudeQ },
      cursor, { feeds },
      { id: 'pw_obsidian', sourceLabel: 'Obsidian 官网网页版', primaryCurrency: 'USD', primaryAmount: (obsidianQ[0] || {}).amount ?? 4.00, familySeats: 1, quotes: obsidianQ },
      { id: 'pw_copilot', sourceLabel: 'GitHub 官网定价页', primaryCurrency: 'USD', primaryAmount: (copilotQ[0] || {}).amount ?? 10.00, familySeats: 1, quotes: copilotQ },
      { id: 'pw_onepassword', sourceLabel: '1Password 官网网页版', primaryCurrency: 'USD', primaryAmount: (onepwQ[0] || {}).amount ?? 2.99, familySeats: 5, quotes: onepwQ },
      { id: 'pw_notion', sourceLabel: 'Notion 官网网页版', primaryCurrency: 'USD', primaryAmount: (notionQ[0] || {}).amount ?? 10.00, familySeats: 1, quotes: notionQ },
      { id: 'pw_dropbox', sourceLabel: 'Dropbox 官网网页版', primaryCurrency: 'USD', primaryAmount: (dropboxQ[0] || {}).amount ?? 9.99, familySeats: 6, quotes: dropboxQ },
    ];
  }

  if (batchIndex === 1) {
    const [netflixQ, icloudQ] = await Promise.all([
      fetchNetflixQuotes(fetchText),
      fetchIcloudQuotes(fetchText),
    ]);
    const refs = getReferenceServices();
    return [
      { id: 'pw_netflix', sourceLabel: 'Netflix 官网帮助中心', primaryCurrency: 'USD',
        primaryAmount: (netflixQ.find((q) => q.region === '美国') || {}).amount ?? 26.99, familySeats: 4, quotes: netflixQ },
      { id: 'pw_icloud', sourceLabel: 'Apple 全球网页定价', primaryCurrency: 'CNY',
        primaryAmount: (icloudQ.find((q) => q.region === '中国大陆') || {}).amount ?? 21.00, familySeats: 6, quotes: icloudQ },
      refs.pw_youtube,
      refs.pw_chatgpt_plus,
      refs.pw_chatgpt_go,
      refs.pw_chatgpt_business,
      refs.pw_google_ai,
      refs.pw_disney_plus,
    ];
  }

  if (batchIndex === 3) {
    const [m365Q, catalog] = await Promise.all([
      fetchMicrosoft365Quotes(fetchText), mergeAllServices(env, 3, [], true),
    ]);
    const microsoft = { id: 'pw_microsoft_365', sourceLabel: 'Microsoft 365 官网网页版', primaryCurrency: 'CNY',
      primaryAmount: m365Q.find(q => q.region === '中国大陆')?.amount ?? 39.80, familySeats: 6, quotes: m365Q };
    const items = catalog.filter(i => i.id !== 'pw_cursor' && i.id !== microsoft.id);
    const feeds = await collectAux(fetchText, env, [...items, microsoft], 3);
    return [microsoft, { feeds }];
  }
  const appleMusicQ = await fetchAppleMusicQuotes(fetchText);
  return [
    { id: 'pw_apple_music', sourceLabel: 'Apple Music 官网网页版', primaryCurrency: 'CNY',
      primaryAmount: (appleMusicQ.find((q) => q.region === '中国大陆') || {}).amount ?? 12.00, familySeats: 6, quotes: appleMusicQ },

  ];
}

async function mergeAllServices(env, freshBatchIdx = null, freshBatchItems = null, officialOnly = false) {
  const byId = {};
  let feeds = [];
  for (const fallback of getFallbackCatalog()) {
    byId[fallback.id] = fallback;
  }
  if (env && env.PRICE_HISTORY) {
    for (let idx = 0; idx < 4; idx++) {
      if (idx === freshBatchIdx) continue;
      try {
        const stored = await env.PRICE_HISTORY.get(`${KV_BATCH_PREFIX}${idx}${KV_BATCH_SUFFIX}`, { type: 'json' });
        if (Array.isArray(stored)) {
          for (const item of stored) {
            if (item?.feeds) feeds.push(...item.feeds);
            else if (item && item.id) byId[item.id] = item;
          }
        }
      } catch (_) {}
    }
  }
  if (Array.isArray(freshBatchItems)) {
    for (const item of freshBatchItems) {
      if (item?.feeds) feeds.push(...item.feeds);
      else if (item && item.id) byId[item.id] = item;
    }
  }
  const items = SERVICE_ORDER.map(id => byId[id]);
  return officialOnly ? items : applySources(items, feeds);
}

async function loadHistoryStore(env) {
  let store = { primary: {}, regions: {} };
  if (env && env.PRICE_HISTORY) {
    try {
      const raw = await env.PRICE_HISTORY.get(KV_HISTORY_KEY, { type: 'json' });
      if (raw && typeof raw === 'object') {
        if (raw.primary && typeof raw.primary === 'object') {
          store.primary = raw.primary;
          store.regions = raw.regions && typeof raw.regions === 'object' ? raw.regions : {};
        } else {
          store.primary = raw;
        }
      }
    } catch (_) {}
  }
  for (const [id, seed] of Object.entries(BASELINE_HISTORY)) {
    if (!Array.isArray(store.primary[id]) || store.primary[id].length === 0) {
      store.primary[id] = seed.map((p) => ({ ...p, live: false }));
    }
  }
  return store;
}

async function snapshotPricesToKv(env, items) {
  const today = new Date().toISOString().slice(0, 10);
  const store = await loadHistoryStore(env);
  let mutated = false;

  for (const item of items) {
    // 1. Primary history
    const arr = Array.isArray(store.primary[item.id]) ? store.primary[item.id] : [];
    const primary = item.quotes.find(q => q.currency === item.primaryCurrency && q.amount === item.primaryAmount);
    const hasLive = Boolean(primary?.live);
    const point = {
      date: today,
      price: item.primaryAmount,
      source: primary?.source || 'ref', note: SOURCE_LABELS[primary?.source || 'ref'],
      live: hasLive,
    };
    const existingIdx = arr.findIndex((p) => p.date === today);
    if (existingIdx >= 0) {
      if (arr[existingIdx].price !== point.price || arr[existingIdx].source !== point.source) {
        arr[existingIdx] = point;
        mutated = true;
      }
    } else {
      arr.push(point);
      arr.sort((a, b) => a.date.localeCompare(b.date));
      if (arr.length > 365) arr.splice(0, arr.length - 365);
      mutated = true;
    }
    store.primary[item.id] = arr;

    // 2. Per-region daily history
    if (!store.regions[item.id] || typeof store.regions[item.id] !== 'object') {
      store.regions[item.id] = {};
    }
    const regMap = store.regions[item.id];
    for (const q of item.quotes) {
      const rArr = Array.isArray(regMap[q.region]) ? regMap[q.region] : [];
      const rPt = {
        date: today,
        price: q.amount,
        source: q.source, currency: q.currency, note: SOURCE_LABELS[q.source],
        live: Boolean(q.live),
      };
      const rIdx = rArr.findIndex((p) => p.date === today);
      if (rIdx >= 0) {
        if (rArr[rIdx].price !== rPt.price || rArr[rIdx].source !== rPt.source) {
          rArr[rIdx] = rPt;
          mutated = true;
        }
      } else {
        rArr.push(rPt);
        rArr.sort((a, b) => a.date.localeCompare(b.date));
        if (rArr.length > 180) rArr.splice(0, rArr.length - 180);
        mutated = true;
      }
      regMap[q.region] = rArr;
    }
  }

  let kvWritten = false;
  if (env && env.PRICE_HISTORY && mutated) {
    await env.PRICE_HISTORY.put(KV_HISTORY_KEY, JSON.stringify(store));
    kvWritten = true;
  }
  return { today, historyStore: store, kvWritten };
}

function buildPricesPayload(items, historyStore, kvEnabled, cached = false) {
  const services = {};
  const countrySet = new Set();
  const enrichedItems = items.map((item) => {
    for (const q of item.quotes) {
      if (q.region) countrySet.add(q.region.split(' ')[0]);
    }
    const hist = (historyStore.primary && historyStore.primary[item.id]) || [];
    const regHist = (historyStore.regions && historyStore.regions[item.id]) || {};
    const entry = {
      id: item.id,
      sourcesUsed: item.sourcesUsed,
      sourceLabel: item.sourceLabel,
      primaryCurrency: item.primaryCurrency,
      primaryAmount: item.primaryAmount,
      familySeats: item.familySeats || 1,
      currentPriceCny: item.primaryCurrency === 'CNY' ? item.primaryAmount : null,
      quotes: item.quotes,
      history: hist,
      regionHistory: regHist,
    };
    services[item.id] = entry;
    return entry;
  });

  const officialLiveCount = items.reduce((a, i) => a + i.quotes.filter(q => q.source === 'official').length, 0);
  const liveQuoteCount = items.reduce((a, i) => a + i.quotes.filter((q) => q.live).length, 0);
  const totalQuoteCount = items.reduce((a, i) => a + i.quotes.length, 0);

  return {
    ok: true,
    source: 'Subly Price Engine v2.2',
    auxPoolCount: AUX_SOURCE_POOL.length,
    dataSources: Object.values(SOURCE_LABELS).filter(label => items.some(i => i.sourcesUsed.includes(label))),
    sourceLinks: Object.fromEntries(AUX_SOURCE_POOL.filter(site => items.some(i => i.sourcesUsed.includes(site.label)))
      .map(site => [site.key, site.link || new URL(site.url).origin + '/'])),
    officialLiveCount,
    auxLiveCount: liveQuoteCount - officialLiveCount,
    refCount: totalQuoteCount - liveQuoteCount,
    kvEnabled,
    cached,
    updatedAt: new Date().toISOString(),
    serviceCount: enrichedItems.length,
    countryCount: countrySet.size,
    liveQuoteCount,
    totalQuoteCount,
    items: enrichedItems,
    services,
  };
}

function lookupPointOnDate(points, targetDate) {
  if (!Array.isArray(points) || points.length === 0) return null;
  const sorted = [...points].sort((a, b) => a.date.localeCompare(b.date));
  let matched = sorted[0];
  for (const pt of sorted) {
    if (pt.date <= targetDate) matched = pt;
    else break;
  }
  return { point: matched, latest: sorted[sorted.length - 1], sorted };
}

async function collectLiveRates(env) {
  const [ecbRes, erRes] = await Promise.allSettled([
    fetchJson('https://api.frankfurter.dev/v1/latest?base=CNY'),
    fetchJson('https://open.er-api.com/v6/latest/CNY'),
  ]);
  const ecbJson = ecbRes.status === 'fulfilled' ? ecbRes.value : null;
  const erJson = erRes.status === 'fulfilled' ? erRes.value : null;
  const ecbRates = (ecbJson && ecbJson.rates) || {};
  const erRates = (erJson && erJson.rates) || {};

  const ratesToCny = { CNY: 1.0 };
  let ecbCount = 0;
  let erCount = 0;

  for (const code of SUPPORTED_CURRENCIES) {
    if (code === 'CNY') continue;
    const ecbVal = Number(ecbRates[code]);
    if (Number.isFinite(ecbVal) && ecbVal > 0) {
      ratesToCny[code] = Number((1 / ecbVal).toFixed(6));
      ecbCount++;
      continue;
    }
    const erVal = Number(erRates[code]);
    if (Number.isFinite(erVal) && erVal > 0) {
      ratesToCny[code] = Number((1 / erVal).toFixed(6));
      erCount++;
      continue;
    }
    ratesToCny[code] = FALLBACK_RATES[code];
  }

  let source = '内置基准汇率';
  if (ecbCount > 0 && erCount > 0) source = '欧洲央行 ECB + Open ER-API (CF)';
  else if (ecbCount > 0) source = '欧洲央行 ECB (CF)';
  else if (erCount > 0) source = 'Open ER-API 官方汇总 (CF)';

  const payload = {
    ok: ecbCount > 0 || erCount > 0,
    base: 'CNY',
    source,
    ecbDate: (ecbJson && ecbJson.date) || null,
    updatedAt: new Date().toISOString(),
    ratesToCny,
  };

  if (env && env.PRICE_HISTORY && payload.ok) {
    try {
      await env.PRICE_HISTORY.put(KV_RATES_KEY, JSON.stringify(payload), { expirationTtl: 86400 });
    } catch (_) {}
  }
  return payload;
}

export default {
  async fetch(request, env, ctx) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }
    const url = new URL(request.url);
    const path = url.pathname;
    const kvEnabled = Boolean(env && env.PRICE_HISTORY);

    if (path === '/' || path === '/health') {
      return jsonResponse({
        ok: true,
        service: 'subly-price-history',
        version: '2.2',
        kvEnabled,
        endpoints: ['/api/prices', '/api/prices/history', '/api/rates', '/api/refresh?batch=0|1|2|3'],
      }, 200, 60);
    }

    if (path === '/api/refresh') {
      const batchParam = Number(url.searchParams.get('batch'));
      const batchIdx = Number.isInteger(batchParam) && batchParam >= 0 && batchParam <= 3 ? batchParam : 0;
      const freshBatchItems = await collectBatch(batchIdx, env);
      if (kvEnabled) {
        await env.PRICE_HISTORY.put(
          `${KV_BATCH_PREFIX}${batchIdx}${KV_BATCH_SUFFIX}`,
          JSON.stringify(freshBatchItems),
          { expirationTtl: 86400 * 7 }
        ).catch(() => {});
      }
      const mergedItems = await mergeAllServices(env, batchIdx, freshBatchItems);
      const { today, historyStore, kvWritten } = await snapshotPricesToKv(env, mergedItems);
      const payload = buildPricesPayload(mergedItems, historyStore, kvEnabled, false);
      if (kvEnabled) {
        await env.PRICE_HISTORY.put(KV_PRICES_CACHE_KEY, JSON.stringify(payload), { expirationTtl: 1800 }).catch(() => {});
      }
      return jsonResponse({
        ok: true,
        batch: batchIdx,
        snapshotDate: today,
        kvEnabled,
        kvWritten,
        serviceCount: payload.serviceCount,
        countryCount: payload.countryCount,
        liveQuoteCount: payload.liveQuoteCount,
        officialLiveCount: payload.officialLiveCount,
        auxLiveCount: payload.auxLiveCount,
        refCount: payload.refCount,
        totalQuoteCount: payload.totalQuoteCount,
      }, 200, 0);
    }

    if (path === '/api/prices') {
      const fresh = url.searchParams.get('fresh') === '1';
      if (kvEnabled && !fresh) {
        try {
          const cachedPayload = await env.PRICE_HISTORY.get(KV_PRICES_CACHE_KEY, { type: 'json' });
          if (cachedPayload && cachedPayload.ok && Array.isArray(cachedPayload.items) && cachedPayload.items.length >= 12) {
            return jsonResponse({ ...cachedPayload, cached: true }, 200, 600);
          }
        } catch (_) {}
      }
      const batchParam = Number(url.searchParams.get('batch'));
      const batchIdx = Number.isInteger(batchParam) && batchParam >= 0 && batchParam <= 3 ? batchParam : 1;
      const freshBatchItems = await collectBatch(batchIdx, env);
      if (kvEnabled) {
        ctx.waitUntil(
          env.PRICE_HISTORY.put(
            `${KV_BATCH_PREFIX}${batchIdx}${KV_BATCH_SUFFIX}`,
            JSON.stringify(freshBatchItems),
            { expirationTtl: 86400 * 7 }
          ).catch(() => {})
        );
      }
      const mergedItems = await mergeAllServices(env, batchIdx, freshBatchItems);
      const { historyStore } = await snapshotPricesToKv(env, mergedItems);
      const payload = buildPricesPayload(mergedItems, historyStore, kvEnabled, false);
      if (kvEnabled) {
        ctx.waitUntil(
          env.PRICE_HISTORY.put(KV_PRICES_CACHE_KEY, JSON.stringify(payload), { expirationTtl: 1800 }).catch(() => {})
        );
      }
      return jsonResponse(payload, 200, fresh ? 0 : 1800);
    }

    if (path === '/api/prices/history') {
      const serviceId = (url.searchParams.get('service') || 'pw_spotify').trim();
      const targetDate = (url.searchParams.get('date') || new Date().toISOString().slice(0, 10)).slice(0, 10);
      const region = (url.searchParams.get('region') || '').trim();
      const store = await loadHistoryStore(env);
      let points = store.primary[serviceId];
      if (region && store.regions[serviceId] && Array.isArray(store.regions[serviceId][region])) {
        points = store.regions[serviceId][region];
      }
      if (!points || points.length === 0) {
        return jsonResponse({ ok: false, error: 'Unknown service or region', serviceId, region }, 404, 60);
      }
      const { point, latest, sorted } = lookupPointOnDate(points, targetDate);
      const diffAmount = Number((point.price - latest.price).toFixed(2));
      const diffPercent = latest.price > 0 ? Number((((point.price - latest.price) / latest.price) * 100).toFixed(1)) : 0;
      return jsonResponse({
        ok: true,
        serviceId,
        region: region || null,
        queryDate: targetDate,
        kvEnabled,
        point,
        latestPoint: latest,
        diffAmount,
        diffPercent,
        history: sorted,
      }, 200, 600);
    }

    if (path === '/api/rates') {
      const ratesPayload = await collectLiveRates(env);
      return jsonResponse(ratesPayload, 200, 3600);
    }

    return jsonResponse({ ok: false, error: 'Not found' }, 404, 60);
  },

  async scheduled(event, env, ctx) {
    ctx.waitUntil((async () => {
      const batchIdx = new Date(event.scheduledTime ?? Date.now()).getUTCHours() % 4;
      const freshBatchItems = await collectBatch(batchIdx, env);
      if (env && env.PRICE_HISTORY) {
        await env.PRICE_HISTORY.put(
          `${KV_BATCH_PREFIX}${batchIdx}${KV_BATCH_SUFFIX}`,
          JSON.stringify(freshBatchItems),
          { expirationTtl: 86400 * 7 }
        ).catch(() => {});
      }
      const mergedItems = await mergeAllServices(env, batchIdx, freshBatchItems);
      const { historyStore } = await snapshotPricesToKv(env, mergedItems);
      if (env && env.PRICE_HISTORY) {
        const payload = buildPricesPayload(mergedItems, historyStore, true, false);
        await env.PRICE_HISTORY.put(KV_PRICES_CACHE_KEY, JSON.stringify(payload), { expirationTtl: 1800 }).catch(() => {});
      }
      await collectLiveRates(env);
    })());
  },
};
