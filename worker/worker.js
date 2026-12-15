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

const KV_HISTORY_KEY = 'price_history_v1';
const KV_RATES_KEY = 'rates_latest_v1';
const KV_PRICES_CACHE_KEY = 'prices_latest_v2';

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

async function fetchText(url, timeoutMs = 5500) {
  const resp = await fetch(url, {
    headers: { 'User-Agent': UA, 'Accept-Language': 'en-US,en;q=0.9' },
    signal: AbortSignal.timeout(timeoutMs),
  });
  if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
  return resp.text();
}

async function fetchJson(url, timeoutMs = 7500) {
  const resp = await fetch(url, {
    headers: { Accept: 'application/json', 'User-Agent': 'Subly/1.0 (+https://subly.abits.top)' },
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
  return decodeEntities(html).replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ');
}

function parseLocalizedNumber(raw, opts = {}) {
  const s = String(raw || '').trim();
  if (!s) return null;
  let normalized;
  if (opts.dotAsThousands) {
    normalized = s.replace(/[.,\s]/g, '');
  } else if (opts.commaAsDecimal) {
    normalized = s.replace(/[.\s]/g, '').replace(/,/g, '.');
  } else {
    normalized = s.replace(/[,\s]/g, '');
  }
  const v = Number(normalized);
  return Number.isFinite(v) ? v : null;
}

const SPOTIFY_SPECS = [
  {
    region: '美国', tier: 'common', currency: 'USD', path: 'us', min: 8, max: 20, fallback: 12.99,
    recurringRx: /(?:then\s+)?\$\s*(\d+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /\$\s*(\d+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
  },
  {
    region: '香港', tier: 'common', currency: 'HKD', path: 'hk-en', min: 45, max: 110, fallback: 78.00,
    recurringRx: /(?:then\s+)?HK\$\s*(\d+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /HK\$\s*(\d+(?:\.\d{1,2})?)/gi,
  },
  {
    region: '日本', tier: 'common', currency: 'JPY', path: 'jp', min: 700, max: 1600, fallback: 1080,
    recurringRx: /月額[^0-9]{0,8}[¥￥]\s*([\d,]+)/g,
    fallbackRx: /[¥￥]\s*([\d,]+)/g,
  },
  {
    region: '新加坡', tier: 'common', currency: 'SGD', path: 'sg-en', min: 7, max: 18, fallback: 11.98,
    recurringRx: /(?:then\s+)?(?:S\$|SGD|\$)\s*(\d+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:S\$|SGD|\$)\s*(\d+(?:\.\d{1,2})?)/gi,
  },
  {
    region: '土耳其', tier: 'low', currency: 'TRY', path: 'tr-en', min: 40, max: 250, fallback: 115.00,
    recurringRx: /(?:then\s+)?(?:TRY|₺)\s*(\d+(?:[.,]\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:TRY|₺)\s*(\d+(?:[.,]\d{1,2})?)|(\d+(?:[.,]\d{1,2})?)\s*TL/gi,
  },
  {
    region: '尼日利亚', tier: 'low', currency: 'NGN', path: 'ng-en', min: 800, max: 3500, fallback: 1300,
    recurringRx: /(?:then\s+)?(?:NGN|₦)\s*([\d,]+)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:NGN|₦)\s*([\d,]+)/gi,
  },
  {
    region: '印度', tier: 'low', currency: 'INR', path: 'in-en', min: 80, max: 260, fallback: 139,
    recurringRx: /(?:then\s+)?(?:₹|INR)\s*([\d,]+)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:₹|INR)\s*([\d,]+)/gi,
  },
  {
    region: '乌克兰', tier: 'low', currency: 'USD', path: 'ua-en', min: 3, max: 10, fallback: 4.99,
    opts: { commaAsDecimal: true },
    recurringRx: /(?:then\s+)?(\d+(?:[.,]\d{1,2})?)\s*US\$\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(\d+(?:[.,]\d{1,2})?)\s*US\$/gi,
  },
  {
    region: '巴基斯坦', tier: 'low', currency: 'PKR', path: 'pk-en', min: 220, max: 800, fallback: 379,
    recurringRx: /(?:then\s+)?(?:PKR|Rs\.?)\s*([\d,]+)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:PKR|Rs\.?)\s*([\d,]+)/gi,
  },
  {
    region: '菲律宾', tier: 'low', currency: 'PHP', path: 'ph-en', min: 90, max: 300, fallback: 169,
    recurringRx: /(?:then\s+)?(?:₱|PHP)\s*([\d,]+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:₱|PHP)\s*([\d,]+(?:\.\d{1,2})?)/gi,
  },
  {
    region: '埃及', tier: 'low', currency: 'EGP', path: 'eg-en', min: 40, max: 180, fallback: 79,
    recurringRx: /(?:then\s+)?(?:EGP|E£)\s*([\d,]+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:EGP|E£)\s*([\d,]+(?:\.\d{1,2})?)/gi,
  },
  {
    region: '印尼', tier: 'low', currency: 'IDR', path: 'id-en', min: 35000, max: 120000, fallback: 59900,
    opts: { dotAsThousands: true },
    recurringRx: /(?:then\s+)?(?:Rp|IDR)\s*([\d.,]+)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:Rp|IDR)\s*([\d.,]+)/gi,
  },
  {
    region: '马来西亚', tier: 'low', currency: 'MYR', path: 'my-en', min: 10, max: 30, fallback: 17.50,
    recurringRx: /(?:then\s+)?(?:RM|MYR)\s*(\d+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:RM|MYR)\s*(\d+(?:\.\d{1,2})?)/gi,
  },
  {
    region: '泰国', tier: 'low', currency: 'THB', path: 'th-en', min: 90, max: 280, fallback: 149,
    recurringRx: /(?:then\s+)?(?:฿|THB)\s*([\d,]+(?:\.\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:฿|THB)\s*([\d,]+(?:\.\d{1,2})?)/gi,
  },
  {
    region: '越南', tier: 'low', currency: 'VND', path: 'vn-en', min: 35000, max: 130000, fallback: 65000,
    recurringRx: /(?:then\s+)?(?:₫\s*([\d,]+)|([\d,]+)\s*(?:₫|VND))\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /₫\s*([\d,]+)|([\d,]+)\s*(?:₫|VND)/gi,
  },
  {
    region: '南非', tier: 'low', currency: 'ZAR', path: 'za-en', min: 45, max: 150, fallback: 69.99,
    opts: { commaAsDecimal: true },
    recurringRx: /(?:then\s+)?(?:R|ZAR)\s*(\d+(?:[.,]\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /(?:R|ZAR)\s*(\d+(?:[.,]\d{1,2})?)/gi,
  },
  {
    region: '巴西', tier: 'low', currency: 'BRL', path: 'br-en', min: 15, max: 45, fallback: 23.90,
    recurringRx: /(?:then\s+)?R\$\s*(\d+(?:[.,]\d{1,2})?)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /R\$\s*(\d+(?:[.,]\d{1,2})?)/gi,
  },
  {
    region: '哥伦比亚', tier: 'low', currency: 'COP', path: 'co-en', min: 10000, max: 35000, fallback: 18500,
    recurringRx: /(?:then\s+)?COP\s*([\d,]+)\s*(?:\/|\s*per\s*)month/gi,
    fallbackRx: /COP\s*([\d,]+)/gi,
  },
];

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

async function fetchSpotifyQuotes() {
  const results = await Promise.allSettled(
    SPOTIFY_SPECS.map(async (s) => {
      const html = await fetchText(`https://www.spotify.com/${s.path}/premium/`);
      const text = stripHtml(html);
      const found =
        matchPriceInRange(text, s.recurringRx, s.min, s.max, s.opts) ??
        matchPriceInRange(text, s.fallbackRx, s.min, s.max, s.opts);
      return { region: s.region, tier: s.tier, currency: s.currency, amount: found ?? s.fallback, live: found !== null };
    })
  );
  return results.map((r, i) =>
    r.status === 'fulfilled'
      ? r.value
      : { region: SPOTIFY_SPECS[i].region, tier: SPOTIFY_SPECS[i].tier, currency: SPOTIFY_SPECS[i].currency, amount: SPOTIFY_SPECS[i].fallback, live: false }
  );
}

const NETFLIX_SPECS = [
  { region: '美国', tier: 'common', currency: 'USD', cc: 'us', min: 18, max: 40, fallback: 26.99 },
  { region: '香港', tier: 'common', currency: 'HKD', cc: 'hk', min: 80, max: 180, fallback: 118 },
  { region: '日本', tier: 'common', currency: 'JPY', cc: 'jp', min: 1500, max: 3800, fallback: 2590 },
  { region: '台湾', tier: 'common', currency: 'TWD', cc: 'tw', min: 320, max: 700, fallback: 460 },
  { region: '土耳其', tier: 'low', currency: 'TRY', cc: 'tr', min: 200, max: 900, fallback: 499.99 },
  { region: '尼日利亚', tier: 'low', currency: 'NGN', cc: 'ng', min: 4000, max: 16000, fallback: 8500 },
  { region: '巴基斯坦', tier: 'low', currency: 'PKR', cc: 'pk', min: 700, max: 2200, fallback: 1100 },
  { region: '印度', tier: 'low', currency: 'INR', cc: 'in', min: 450, max: 1200, fallback: 649 },
  { region: '菲律宾', tier: 'low', currency: 'PHP', cc: 'ph', min: 400, max: 1000, fallback: 619 },
  { region: '埃及', tier: 'low', currency: 'EGP', cc: 'eg', min: 120, max: 500, fallback: 270 },
  { region: '印尼', tier: 'low', currency: 'IDR', cc: 'id', min: 120000, max: 300000, fallback: 186000 },
  { region: '马来西亚', tier: 'low', currency: 'MYR', cc: 'my', min: 45, max: 110, fallback: 69.90 },
  { region: '泰国', tier: 'low', currency: 'THB', cc: 'th', min: 280, max: 650, fallback: 419 },
  { region: '越南', tier: 'low', currency: 'VND', cc: 'vn', min: 180000, max: 480000, fallback: 318000 },
  { region: '南非', tier: 'low', currency: 'ZAR', cc: 'za', min: 140, max: 380, fallback: 229 },
  { region: '哥伦比亚', tier: 'low', currency: 'COP', cc: 'co', min: 32000, max: 90000, fallback: 50900 },
];

async function fetchNetflixQuotes() {
  const results = await Promise.allSettled(
    NETFLIX_SPECS.map(async (s) => {
      const html = await fetchText(`https://help.netflix.com/en/node/24926/${s.cc}`);
      const text = stripHtml(html);
      let found = null;
      const m = text.match(/Premium\s*(?:\*|:)\s*([^/\n]{1,45})\/\s*month/i);
      if (m) {
        const numMatch = m[1].match(/\d[\d.,]*/);
        if (numMatch) {
          const val = parseLocalizedNumber(numMatch[0]);
          if (val !== null && val >= s.min && val <= s.max) {
            found = val;
          }
        }
      }
      return { region: s.region, tier: s.tier, currency: s.currency, amount: found ?? s.fallback, live: found !== null };
    })
  );
  return results.map((r, i) =>
    r.status === 'fulfilled'
      ? r.value
      : { region: NETFLIX_SPECS[i].region, tier: NETFLIX_SPECS[i].tier, currency: NETFLIX_SPECS[i].currency, amount: NETFLIX_SPECS[i].fallback, live: false }
  );
}

const ICLOUD_SPECS = [
  { region: '中国大陆', tier: 'common', currency: 'CNY', anchorRx: /China mainland[^()]{0,12}\(CNY\)/, min: 15, max: 35, fallback: 21.00, rx: /[¥￥]\s*([\d,]+(?:\.\d{1,2})?)/g },
  { region: '香港', tier: 'common', currency: 'HKD', anchorRx: /Hong Kong[^()]{0,12}\(HKD\)/, min: 15, max: 35, fallback: 23.00, rx: /HK\$\s*(\d+(?:\.\d{1,2})?)/g },
  { region: '美国', tier: 'common', currency: 'USD', anchorRx: /United States[^()]{0,12}\(USD\)/, min: 2, max: 5, fallback: 2.99, rx: /\$\s*(\d+(?:\.\d{1,2})?)/g },
  { region: '日本', tier: 'common', currency: 'JPY', anchorRx: /Japan[^()]{0,12}\(JPY\)/, min: 350, max: 800, fallback: 540, rx: /[¥￥]\s*([\d,]+)/g },
  { region: '台湾', tier: 'common', currency: 'TWD', anchorRx: /Taiwan[^()]{0,12}\(TWD\)/, min: 70, max: 130, fallback: 90, rx: /NT\$\s*([\d,]+)/g },
  { region: '土耳其', tier: 'low', currency: 'TRY', anchorRx: /T[üu]rkiye[^()]{0,12}\(TRY\)/, min: 60, max: 350, fallback: 169.99, rx: /(\d+(?:\.\d{1,2})?)\s*TL|(?:TRY|₺)\s*(\d+(?:\.\d{1,2})?)/gi },
  { region: '尼日利亚', tier: 'low', currency: 'NGN', anchorRx: /Nigeria[^()]{0,12}\(NGN\)/, min: 2000, max: 9000, fallback: 4500, rx: /(?:₦|NGN)\s*([\d,]+)/gi },
  { region: '印度', tier: 'low', currency: 'INR', anchorRx: /India[^()]{0,12}\(INR\)/, min: 150, max: 350, fallback: 219, rx: /(?:Rs\.?|₹|INR)\s*([\d,]+)/gi },
  { region: '巴西', tier: 'low', currency: 'BRL', anchorRx: /Brazil[^()]{0,12}\(BRL\)/, min: 10, max: 35, fallback: 19.90, rx: /R\$\s*(\d+(?:[.,]\d{1,2})?)/g },
  { region: '菲律宾', tier: 'low', currency: 'PHP', anchorRx: /Philippines[^()]{0,12}\(PHP\)/, min: 120, max: 320, fallback: 199, rx: /(?:₱|PHP)\s*([\d,]+(?:\.\d{1,2})?)/gi },
  { region: '埃及', tier: 'low', currency: 'EGP', anchorRx: /Egypt[^()]{0,12}\(EGP\)/, min: 80, max: 320, fallback: 179.99, rx: /(?:EGP|E£)\s*([\d,]+(?:\.\d{1,2})?)/gi },
  { region: '印尼', tier: 'low', currency: 'IDR', anchorRx: /Indonesia[^()]{0,12}\(IDR\)/, min: 35000, max: 100000, fallback: 59000, rx: /(?:Rp|IDR)\s*([\d.,]+)/gi },
  { region: '马来西亚', tier: 'low', currency: 'MYR', anchorRx: /Malaysia[^()]{0,12}\(MYR\)/, min: 8, max: 25, fallback: 11.90, rx: /(?:RM|MYR)\s*(\d+(?:\.\d{1,2})?)/gi },
  { region: '泰国', tier: 'low', currency: 'THB', anchorRx: /Thailand[^()]{0,12}\(THB\)/, min: 65, max: 180, fallback: 99, rx: /(?:฿|THB)\s*([\d,]+(?:\.\d{1,2})?)/gi },
  { region: '越南', tier: 'low', currency: 'VND', anchorRx: /Vietnam[^()]{0,12}\(VND\)/, min: 45000, max: 150000, fallback: 89000, rx: /₫\s*([\d.,]+)|([\d.,]+)\s*(?:₫|VND)/gi },
  { region: '南非', tier: 'low', currency: 'ZAR', anchorRx: /South Africa[^()]{0,12}\(ZAR\)/, min: 35, max: 120, fallback: 59.99, rx: /(?:R|ZAR)\s*(\d+(?:\.\d{1,2})?)/gi },
  { region: '哥伦比亚', tier: 'low', currency: 'COP', anchorRx: /Colombia[^()]{0,12}\(COP\)/, min: 7000, max: 25000, fallback: 12900, rx: /(?:COP|\$)\s*([\d.,]+)/gi },
];

async function fetchIcloudQuotes() {
  let plain = '';
  try {
    const html = await fetchText('https://support.apple.com/en-us/108047');
    plain = stripHtml(html);
  } catch (_) {}

  return ICLOUD_SPECS.map((s) => {
    let found = null;
    if (plain) {
      const am = plain.match(s.anchorRx);
      if (am && typeof am.index === 'number') {
        const start = am.index + am[0].length;
        const slice = plain.slice(start, start + 140);
        const candidates = [];
        for (const m of slice.matchAll(s.rx)) {
          const raw = (m[1] || m[2] || '').replace(',', '.');
          const val = Number(raw.replace(/[^0-9.]/g, ''));
          if (Number.isFinite(val)) candidates.push(val);
        }
        if (candidates.length >= 2 && candidates[1] >= s.min && candidates[1] <= s.max) {
          found = candidates[1];
        } else {
          const hit = candidates.find((v) => v >= s.min && v <= s.max);
          if (hit !== undefined) found = hit;
        }
      }
    }
    return { region: s.region, tier: s.tier, currency: s.currency, amount: found ?? s.fallback, live: found !== null };
  });
}

async function fetchClaudeQuotes() {
  let proMonthly = null;
  let proAnnual = null;
  let maxMonthly = null;
  try {
    const html = await fetchText('https://claude.com/pricing');
    const text = stripHtml(html);
    const mMonthly = text.match(/\$\s*(\d+(?:\.\d{1,2})?)\s*if\s+billed\s+monthly/i);
    if (mMonthly) {
      const v = Number(mMonthly[1]);
      if (v >= 15 && v <= 35) proMonthly = v;
    }
    const mAnnual = text.match(/Pro[\s\S]{0,180}\$\s*(\d+(?:\.\d{1,2})?)\s*Per\s+month\s+with\s+annual/i);
    if (mAnnual) {
      const v = Number(mAnnual[1]);
      if (v >= 10 && v <= 25) proAnnual = v;
    }
    const mMax = text.match(/Max[\s\S]{0,120}\$\s*(\d+(?:\.\d{1,2})?)\s*Per\s+month/i);
    if (mMax) {
      const v = Number(mMax[1]);
      if (v >= 60 && v <= 250) maxMonthly = v;
    }
  } catch (_) {}

  return [
    { region: '美国 (月付)', tier: 'common', currency: 'USD', amount: proMonthly ?? 20.00, live: proMonthly !== null },
    { region: '美国 (年付折算)', tier: 'common', currency: 'USD', amount: proAnnual ?? 17.00, live: proAnnual !== null },
    { region: 'Max 月付 (官网)', tier: 'common', currency: 'USD', amount: maxMonthly ?? 100.00, live: maxMonthly !== null },
    { region: '新加坡', tier: 'common', currency: 'SGD', amount: 27.98, live: false },
    { region: '日本', tier: 'common', currency: 'JPY', amount: 3000, live: false },
    { region: '菲律宾', tier: 'low', currency: 'PHP', amount: 1150, live: false },
    { region: '马来西亚', tier: 'low', currency: 'MYR', amount: 89.90, live: false },
    { region: '印度', tier: 'low', currency: 'INR', amount: 1799, live: false },
  ];
}

async function fetchCursorQuotes() {
  const seen = new Map();
  try {
    const html = await fetchText('https://cursor.com/pricing');
    const text = stripHtml(html);
    for (const m of text.matchAll(/(Plus|Pro|Premium|Super)\s+\$\s*(\d+(?:\.\d{1,2})?)\s*\/\s*month/gi)) {
      const rawTier = m[1];
      const tierKey = rawTier.toLowerCase();
      const amount = Number(m[2]);
      if (!seen.has(tierKey) && Number.isFinite(amount) && amount > 0 && amount <= 300) {
        const displayTier = rawTier.charAt(0).toUpperCase() + rawTier.slice(1).toLowerCase();
        seen.set(tierKey, {
          region: `${displayTier} (官网网页版)`,
          tier: 'common',
          currency: 'USD',
          amount,
          live: true,
        });
      }
    }
  } catch (_) {}

  if (seen.size > 0) {
    return Array.from(seen.values());
  }
  return [
    { region: 'Plus (官网网页版)', tier: 'common', currency: 'USD', amount: 8.00, live: false },
    { region: 'Premium (官网网页版)', tier: 'common', currency: 'USD', amount: 30.00, live: false },
    { region: 'Super (官网网页版)', tier: 'common', currency: 'USD', amount: 100.00, live: false },
  ];
}

async function fetchObsidianQuotes() {
  let annual = null;
  let monthly = null;
  try {
    const html = await fetchText('https://obsidian.md/pricing');
    const text = stripHtml(html);
    const idx = text.toLowerCase().indexOf('sync');
    const slice = idx !== -1 ? text.slice(idx, idx + 600) : text;
    const mAnn = slice.match(/\$\s*(\d+(?:\.\d{1,2})?)\s*USD[^$]{0,60}billed\s+annually/i);
    if (mAnn) {
      const v = Number(mAnn[1]);
      if (v >= 2 && v <= 12) annual = v;
    }
    const mMon = slice.match(/\$\s*(\d+(?:\.\d{1,2})?)\s*USD[^$]{0,60}billed\s+monthly/i);
    if (mMon) {
      const v = Number(mMon[1]);
      if (v >= 3 && v <= 15) monthly = v;
    }
  } catch (_) {}

  return [
    { region: 'Sync 年付折算', tier: 'common', currency: 'USD', amount: annual ?? 4.00, live: annual !== null },
    { region: 'Sync 按月付费', tier: 'common', currency: 'USD', amount: monthly ?? 5.00, live: monthly !== null },
  ];
}

const BASELINE_HISTORY = {
  pw_chatgpt_plus: [
    { date: '2026-01-15', price: 20.0, note: 'Plus 官网网页价' },
    { date: '2026-04-01', price: 20.0, note: '春季模型扩容保持原价' },
    { date: '2026-07-01', price: 20.0, note: 'Q3 网页稳定价' },
    { date: '2026-10-01', price: 20.0, note: 'OpenAI Web 标准月费' },
  ],
  pw_claude: [
    { date: '2026-01-15', price: 20.0, note: 'Claude Pro 网页月费' },
    { date: '2026-05-01', price: 20.0, note: '网页直付价稳定' },
    { date: '2026-09-01', price: 20.0, note: 'Anthropic 官网定价' },
  ],
  pw_spotify: [
    { date: '2026-01-10', price: 11.99, note: 'US Individual 网页价' },
    { date: '2026-05-10', price: 11.99, note: '春季官网原价' },
    { date: '2026-08-15', price: 12.99, note: '北美上调至 $12.99' },
  ],
  pw_youtube: [
    { date: '2026-01-15', price: 13.99, note: 'US 网页版直购价' },
    { date: '2026-06-01', price: 13.99, note: '无 App Store 抽成原价' },
    { date: '2026-10-01', price: 13.99, note: 'YouTube Web 常规月费' },
  ],
  pw_netflix: [
    { date: '2026-01-20', price: 22.99, note: 'US 4K Premium 调价前' },
    { date: '2026-04-15', price: 24.99, note: '北美 4K 档调价' },
    { date: '2026-09-20', price: 26.99, note: 'US 4K Premium 官网标准价' },
  ],
  pw_icloud: [
    { date: '2026-01-10', price: 21.0, note: '国区 200GB 官网标准价' },
    { date: '2026-06-15', price: 21.0, note: 'Apple 官方价稳定' },
    { date: '2026-10-15', price: 21.0, note: '200GB 月费基准' },
  ],
  pw_google_ai: [
    { date: '2026-02-01', price: 19.99, note: 'Google One AI Pro 2TB' },
    { date: '2026-07-01', price: 19.99, note: '网页标准月费' },
  ],
  pw_cursor: [
    { date: '2026-01-10', price: 20.0, note: 'Cursor Pro 官网月费' },
    { date: '2026-06-10', price: 20.0, note: '官方统一定价' },
  ],
  pw_obsidian: [
    { date: '2026-01-10', price: 8.0, note: 'Obsidian Sync 旧档月付' },
    { date: '2026-05-01', price: 4.0, note: '新增 Sync 年付 $4/月档位' },
    { date: '2026-10-01', price: 4.0, note: 'Standard 年付稳定价' },
  ],
};

async function collectLivePrices() {
  const [spotifyQuotes, netflixQuotes, icloudQuotes, claudeQuotes, cursorQuotes, obsidianQuotes] = await Promise.all([
    fetchSpotifyQuotes(),
    fetchNetflixQuotes(),
    fetchIcloudQuotes(),
    fetchClaudeQuotes(),
    fetchCursorQuotes(),
    fetchObsidianQuotes(),
  ]);

  const cursorPrimary =
    (cursorQuotes.find((q) => q.region.toLowerCase().startsWith('pro')) ||
      cursorQuotes.find((q) => q.region.toLowerCase().startsWith('plus')) ||
      cursorQuotes[0] || {}).amount ?? 20.00;

  return [
    {
      id: 'pw_chatgpt_plus',
      sourceLabel: 'OpenAI 官网定价参考',
      primaryCurrency: 'USD',
      primaryAmount: 20.00,
      quotes: [
        { region: '美国', tier: 'common', currency: 'USD', amount: 20.00, live: false },
        { region: '日本', tier: 'common', currency: 'JPY', amount: 3000, live: false },
        { region: '欧洲区', tier: 'common', currency: 'EUR', amount: 23.00, live: false },
        { region: '菲律宾', tier: 'low', currency: 'PHP', amount: 1190, live: false },
        { region: '印度', tier: 'low', currency: 'INR', amount: 1999, live: false },
        { region: '巴西', tier: 'low', currency: 'BRL', amount: 109.90, live: false },
        { region: '越南', tier: 'low', currency: 'VND', amount: 529000, live: false },
        { region: '泰国', tier: 'low', currency: 'THB', amount: 699, live: false },
      ],
    },
    {
      id: 'pw_claude',
      sourceLabel: 'Anthropic 官网网页版',
      primaryCurrency: 'USD',
      primaryAmount: (claudeQuotes.find((q) => q.region === '美国 (月付)') || {}).amount ?? 20.00,
      quotes: claudeQuotes,
    },
    {
      id: 'pw_spotify',
      sourceLabel: 'Spotify 官网网页版',
      primaryCurrency: 'USD',
      primaryAmount: (spotifyQuotes.find((q) => q.currency === 'USD' && q.region === '美国') || {}).amount ?? 12.99,
      quotes: spotifyQuotes,
    },
    {
      id: 'pw_youtube',
      sourceLabel: 'YouTube 官网定价参考',
      primaryCurrency: 'USD',
      primaryAmount: 13.99,
      quotes: [
        { region: '香港', tier: 'common', currency: 'HKD', amount: 78.00, live: false },
        { region: '日本', tier: 'common', currency: 'JPY', amount: 1280, live: false },
        { region: '美国', tier: 'common', currency: 'USD', amount: 13.99, live: false },
        { region: '台湾', tier: 'common', currency: 'TWD', amount: 199, live: false },
        { region: '尼日利亚', tier: 'low', currency: 'NGN', amount: 1700, live: false },
        { region: '土耳其', tier: 'low', currency: 'TRY', amount: 79.99, live: false },
        { region: '印度', tier: 'low', currency: 'INR', amount: 149, live: false },
        { region: '巴基斯坦', tier: 'low', currency: 'PKR', amount: 479, live: false },
        { region: '菲律宾', tier: 'low', currency: 'PHP', amount: 189, live: false },
        { region: '埃及', tier: 'low', currency: 'EGP', amount: 89.99, live: false },
        { region: '印尼', tier: 'low', currency: 'IDR', amount: 69000, live: false },
        { region: '马来西亚', tier: 'low', currency: 'MYR', amount: 20.90, live: false },
        { region: '泰国', tier: 'low', currency: 'THB', amount: 179, live: false },
        { region: '越南', tier: 'low', currency: 'VND', amount: 79000, live: false },
        { region: '哥伦比亚', tier: 'low', currency: 'COP', amount: 20900, live: false },
      ],
    },
    {
      id: 'pw_netflix',
      sourceLabel: 'Netflix 官网帮助中心',
      primaryCurrency: 'USD',
      primaryAmount: (netflixQuotes.find((q) => q.currency === 'USD') || {}).amount ?? 26.99,
      quotes: netflixQuotes,
    },
    {
      id: 'pw_icloud',
      sourceLabel: 'Apple 全球网页定价',
      primaryCurrency: 'CNY',
      primaryAmount: (icloudQuotes.find((q) => q.currency === 'CNY') || {}).amount ?? 21.00,
      quotes: icloudQuotes,
    },
    {
      id: 'pw_google_ai',
      sourceLabel: 'Google One 官网参考',
      primaryCurrency: 'USD',
      primaryAmount: 19.99,
      quotes: [
        { region: '美国', tier: 'common', currency: 'USD', amount: 19.99, live: false },
        { region: '日本', tier: 'common', currency: 'JPY', amount: 2900, live: false },
        { region: '香港', tier: 'common', currency: 'HKD', amount: 158.00, live: false },
        { region: '土耳其', tier: 'low', currency: 'TRY', amount: 719.99, live: false },
        { region: '印度', tier: 'low', currency: 'INR', amount: 1950, live: false },
        { region: '菲律宾', tier: 'low', currency: 'PHP', amount: 1100, live: false },
        { region: '印尼', tier: 'low', currency: 'IDR', amount: 309000, live: false },
        { region: '马来西亚', tier: 'low', currency: 'MYR', amount: 97.99, live: false },
        { region: '泰国', tier: 'low', currency: 'THB', amount: 750, live: false },
      ],
    },
    {
      id: 'pw_cursor',
      sourceLabel: 'Cursor 官网网页版',
      primaryCurrency: 'USD',
      primaryAmount: cursorPrimary,
      quotes: cursorQuotes,
    },
    {
      id: 'pw_obsidian',
      sourceLabel: 'Obsidian 官网网页版',
      primaryCurrency: 'USD',
      primaryAmount: (obsidianQuotes[0] || {}).amount ?? 4.00,
      quotes: obsidianQuotes,
    },
  ];
}

async function loadHistoryStore(env) {
  let store = {};
  if (env && env.PRICE_HISTORY) {
    try {
      const raw = await env.PRICE_HISTORY.get(KV_HISTORY_KEY, { type: 'json' });
      if (raw && typeof raw === 'object') store = raw;
    } catch (_) {}
  }
  for (const [id, seed] of Object.entries(BASELINE_HISTORY)) {
    if (!Array.isArray(store[id]) || store[id].length === 0) {
      store[id] = seed.map((p) => ({ ...p, live: false }));
    }
  }
  return store;
}

async function snapshotPricesToKv(env, items) {
  const today = new Date().toISOString().slice(0, 10);
  const store = await loadHistoryStore(env);
  let mutated = false;

  for (const item of items) {
    const arr = Array.isArray(store[item.id]) ? store[item.id] : [];
    const hasLive = item.quotes.some((q) => q.live);
    const point = {
      date: today,
      price: item.primaryAmount,
      note: hasLive ? 'CF 官网网页版实抓' : 'CF 每日价格快照',
      live: hasLive,
    };
    const existingIdx = arr.findIndex((p) => p.date === today);
    if (existingIdx >= 0) {
      if (arr[existingIdx].price !== point.price || (!arr[existingIdx].live && point.live)) {
        arr[existingIdx] = point;
        mutated = true;
      }
    } else {
      arr.push(point);
      arr.sort((a, b) => a.date.localeCompare(b.date));
      if (arr.length > 365) arr.splice(0, arr.length - 365);
      mutated = true;
    }
    store[item.id] = arr;
  }

  let kvWritten = false;
  if (env && env.PRICE_HISTORY && mutated) {
    await env.PRICE_HISTORY.put(KV_HISTORY_KEY, JSON.stringify(store));
    kvWritten = true;
  }
  return { today, historyMap: store, kvWritten };
}

function buildPricesPayload(items, historyMap, kvEnabled, cached = false) {
  const services = {};
  const enrichedItems = items.map((item) => {
    const hist = historyMap[item.id] || [];
    const entry = {
      id: item.id,
      sourceLabel: item.sourceLabel,
      primaryCurrency: item.primaryCurrency,
      primaryAmount: item.primaryAmount,
      currentPriceCny: item.primaryCurrency === 'CNY' ? item.primaryAmount : null,
      quotes: item.quotes,
      history: hist,
    };
    services[item.id] = entry;
    return entry;
  });
  const liveQuoteCount = items.reduce((a, i) => a + i.quotes.filter((q) => q.live).length, 0);
  const totalQuoteCount = items.reduce((a, i) => a + i.quotes.length, 0);
  return {
    ok: true,
    source: kvEnabled ? 'Cloudflare Worker + KV 官网实时抓取' : 'Cloudflare Worker 官网实时抓取',
    kvEnabled,
    cached,
    updatedAt: new Date().toISOString(),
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
        kvEnabled,
        endpoints: ['/api/prices', '/api/prices/history', '/api/rates', '/api/refresh'],
      }, 200, 60);
    }

    if (path === '/api/refresh') {
      const items = await collectLivePrices();
      const { today, historyMap, kvWritten } = await snapshotPricesToKv(env, items);
      const payload = buildPricesPayload(items, historyMap, kvEnabled, false);
      if (kvEnabled) {
        try {
          await env.PRICE_HISTORY.put(KV_PRICES_CACHE_KEY, JSON.stringify(payload), { expirationTtl: 1800 });
        } catch (_) {}
      }
      return jsonResponse({
        ok: true,
        snapshotDate: today,
        kvEnabled,
        kvWritten,
        liveQuoteCount: payload.liveQuoteCount,
        totalQuoteCount: payload.totalQuoteCount,
        serviceCount: items.length,
        historyPointsTotal: Object.values(historyMap).reduce((a, arr) => a + arr.length, 0),
      }, 200, 0);
    }

    if (path === '/api/prices') {
      const fresh = url.searchParams.get('fresh') === '1';
      if (kvEnabled && !fresh) {
        try {
          const cachedPayload = await env.PRICE_HISTORY.get(KV_PRICES_CACHE_KEY, { type: 'json' });
          if (cachedPayload && cachedPayload.ok && Array.isArray(cachedPayload.items)) {
            return jsonResponse({ ...cachedPayload, cached: true }, 200, 600);
          }
        } catch (_) {}
      }
      const items = await collectLivePrices();
      const { historyMap } = await snapshotPricesToKv(env, items);
      const payload = buildPricesPayload(items, historyMap, kvEnabled, false);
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
      const store = await loadHistoryStore(env);
      const points = store[serviceId];
      if (!points) {
        return jsonResponse({ ok: false, error: 'Unknown service', serviceId }, 404, 60);
      }
      const { point, latest, sorted } = lookupPointOnDate(points, targetDate);
      const diffAmount = Number((point.price - latest.price).toFixed(2));
      const diffPercent = latest.price > 0 ? Number((((point.price - latest.price) / latest.price) * 100).toFixed(1)) : 0;
      return jsonResponse({
        ok: true,
        serviceId,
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
      const items = await collectLivePrices();
      const { historyMap } = await snapshotPricesToKv(env, items);
      if (env && env.PRICE_HISTORY) {
        const payload = buildPricesPayload(items, historyMap, true, false);
        await env.PRICE_HISTORY.put(KV_PRICES_CACHE_KEY, JSON.stringify(payload), { expirationTtl: 1800 }).catch(() => {});
      }
      await collectLiveRates(env);
    })());
  },
};
