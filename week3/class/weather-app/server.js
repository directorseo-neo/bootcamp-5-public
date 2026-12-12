// ── Module imports ───────────────────────────
const express = require('express');
const path = require('path');

// 로컬에서는 같은 폴더의 .env 를 읽는다 (Node 20.12+ 내장 기능, Vercel에서는 환경변수 사용)
try { process.loadEnvFile(path.join(__dirname, '.env')); } catch { /* .env 없으면 무시 */ }

// ── App init & config ────────────────────────
const app = express();
const PORT = process.env.PORT || 3000;
const API_KEY = (process.env.OPENWEATHER_API_KEY || '').trim();
const OWM_BASE = 'https://api.openweathermap.org/data/2.5';
const CACHE_TTL_MS = 10 * 60 * 1000; // 같은 도시는 10분 동안 캐시 (무료 호출 한도 보호)

// ── In-memory data stores ────────────────────
// 클라이언트(index.html)의 도시 목록과 같은 id 를 쓴다
const CITIES = [
  { id: 'seoul',     name: '서울', region: '서울특별시',     lat: 37.5665, lon: 126.9780 },
  { id: 'incheon',   name: '인천', region: '인천광역시',     lat: 37.4563, lon: 126.7052 },
  { id: 'chuncheon', name: '춘천', region: '강원특별자치도', lat: 37.8813, lon: 127.7298 },
  { id: 'gangneung', name: '강릉', region: '강원특별자치도', lat: 37.7519, lon: 128.8761 },
  { id: 'daejeon',   name: '대전', region: '대전광역시',     lat: 36.3504, lon: 127.3845 },
  { id: 'daegu',     name: '대구', region: '대구광역시',     lat: 35.8714, lon: 128.6014 },
  { id: 'gwangju',   name: '광주', region: '광주광역시',     lat: 35.1595, lon: 126.8526 },
  { id: 'ulsan',     name: '울산', region: '울산광역시',     lat: 35.5384, lon: 129.3114 },
  { id: 'busan',     name: '부산', region: '부산광역시',     lat: 35.1796, lon: 129.0756 },
  { id: 'jeju',      name: '제주', region: '제주특별자치도', lat: 33.4996, lon: 126.5312 },
];
const cache = new Map(); // cityId → { at, data }

// ── Helpers ──────────────────────────────────
const WIND_DIRS = ['북', '북동', '동', '남동', '남', '남서', '서', '북서'];

class ApiError extends Error {
  constructor(status, message) { super(message); this.status = status; }
}

// OpenWeather 날씨 코드 → 클라이언트의 6가지 상태
function toCondition(id) {
  if (id >= 200 && id < 600) return 'rain';   // 뇌우·이슬비·비
  if (id >= 600 && id < 700) return 'snow';
  if (id >= 700 && id < 800) return 'fog';    // 안개·연무·황사 등
  if (id === 800) return 'sunny';
  if (id <= 802) return 'partly';
  return 'cloudy';
}

const round1 = (n) => Math.round(n * 10) / 10;
const iso = (unixSec) => new Date(unixSec * 1000).toISOString();

// 도시 현지 시각 기준 'HH:MM' / 'YYYY-MM-DD'
function localParts(unixSec, tzOffsetSec) {
  const d = new Date((unixSec + tzOffsetSec) * 1000);
  const p = (n) => String(n).padStart(2, '0');
  return {
    hhmm: `${p(d.getUTCHours())}:${p(d.getUTCMinutes())}`,
    dateKey: `${d.getUTCFullYear()}-${p(d.getUTCMonth() + 1)}-${p(d.getUTCDate())}`,
  };
}

async function owmGet(endpoint, { lat, lon }) {
  const url = `${OWM_BASE}/${endpoint}?lat=${lat}&lon=${lon}&units=metric&lang=kr&appid=${API_KEY}`;
  const res = await fetch(url);
  if (res.status === 401) {
    throw new ApiError(502, 'OpenWeather API 키가 유효하지 않아요. 새로 발급한 키는 활성화까지 최대 2시간 걸릴 수 있어요.');
  }
  if (res.status === 429) throw new ApiError(503, 'OpenWeather 호출 한도를 넘었어요. 잠시 후 다시 시도해 주세요.');
  if (!res.ok) throw new ApiError(502, `OpenWeather 응답 오류 (${res.status})`);
  return res.json();
}

// 3개 API 응답을 클라이언트가 쓰는 형태 { city, updatedAt, current, hourly, daily } 로 변환
function buildWeather(city, cur, fc, air) {
  const tz = cur.timezone; // 초 단위 UTC 오프셋
  const items = fc.list;

  // 5일 예보(3시간 간격)를 현지 날짜별로 묶어 일별 예보 만들기
  const groups = new Map();
  for (const it of items) {
    const key = localParts(it.dt, tz).dateKey;
    if (!groups.has(key)) groups.set(key, []);
    groups.get(key).push(it);
  }
  const todayKey = localParts(cur.dt, tz).dateKey;
  if (!groups.has(todayKey)) groups.set(todayKey, []); // 밤늦게는 오늘 예보가 비어 있을 수 있음

  const daily = [...groups.entries()]
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([key, list]) => {
      const isToday = key === todayKey;
      const temps = list.map((i) => i.main.temp);
      if (isToday) temps.push(cur.main.temp);
      // 한낮(12~15시) 날씨를 그날의 대표 날씨로, 없으면 가장 가까운 시간
      const rep = list.reduce((best, i) => {
        const h = Number(localParts(i.dt, tz).hhmm.slice(0, 2));
        const score = Math.abs(h - 13);
        return !best || score < best.score ? { i, score } : best;
      }, null);
      const repId = rep ? rep.i.weather[0].id : cur.weather[0].id;
      return {
        date: `${key}T00:00:00+09:00`,
        cond: toCondition(repId),
        hi: round1(Math.max(...temps)),
        lo: round1(Math.min(...temps)),
        precip: Math.round(Math.max(0, ...list.map((i) => i.pop || 0)) * 100),
        humidity: list.length
          ? Math.round(list.reduce((s, i) => s + i.main.humidity, 0) / list.length)
          : cur.main.humidity,
        wind: round1(Math.max(cur.wind.speed, ...list.map((i) => i.wind.speed))),
        uv: null, // 무료 API에는 자외선 지수가 없음
      };
    });

  // 시간별: 현재 + 3시간 간격 예보 8개 (약 24시간)
  const hourly = [
    { time: iso(cur.dt), temp: round1(cur.main.temp), cond: toCondition(cur.weather[0].id),
      isNight: cur.weather[0].icon.endsWith('n'), precip: Math.round((items[0]?.pop || 0) * 100) },
    ...items.slice(0, 8).map((i) => ({
      time: iso(i.dt), temp: round1(i.main.temp), cond: toCondition(i.weather[0].id),
      isNight: i.weather[0].icon.endsWith('n'), precip: Math.round((i.pop || 0) * 100),
    })),
  ];

  const today = daily.find((d) => d.date.startsWith(todayKey)) || daily[0];
  const comp = air?.list?.[0]?.components || {};

  return {
    city: { id: city.id, name: city.name, region: city.region },
    updatedAt: iso(cur.dt),
    current: {
      temp: round1(cur.main.temp),
      cond: toCondition(cur.weather[0].id),
      description: cur.weather[0].description, // 예: '튼구름', '맑음'
      isNight: cur.weather[0].icon.endsWith('n'),
      feelsLike: round1(cur.main.feels_like),
      hi: today.hi,
      lo: today.lo,
      humidity: cur.main.humidity,
      wind: round1(cur.wind.speed),
      windDir: WIND_DIRS[Math.round(((cur.wind.deg || 0) % 360) / 45) % 8],
      uv: null,
      pressure: cur.main.pressure,
      visibility: round1((cur.visibility ?? 10000) / 1000),
      sunrise: localParts(cur.sys.sunrise, tz).hhmm,
      sunset: localParts(cur.sys.sunset, tz).hhmm,
      pm10: comp.pm10 != null ? Math.round(comp.pm10) : null,
      pm25: comp.pm2_5 != null ? Math.round(comp.pm2_5) : null,
      precip: today.precip,
    },
    hourly,
    daily,
  };
}

async function getWeather(city) {
  const hit = cache.get(city.id);
  if (hit && Date.now() - hit.at < CACHE_TTL_MS) return hit.data;

  const [cur, fc, air] = await Promise.all([
    owmGet('weather', city),
    owmGet('forecast', city),
    owmGet('air_pollution', city).catch(() => null), // 미세먼지는 실패해도 나머지는 보여준다
  ]);
  const data = buildWeather(city, cur, fc, air);
  cache.set(city.id, { at: Date.now(), data });
  return data;
}

// ── Middleware ───────────────────────────────
app.use(express.json());
app.use(express.static(path.join(__dirname), { dotfiles: 'ignore' })); // .env 는 절대 서빙하지 않음

// ── API routes ───────────────────────────────
app.get('/api/cities', (_req, res) => {
  res.json({ success: true, data: CITIES.map(({ id, name, region }) => ({ id, name, region })) });
});

app.get('/api/weather', async (req, res) => {
  try {
    const cityId = String(req.query.city || '').trim().toLowerCase();
    if (!cityId) return res.status(400).json({ success: false, message: 'city 쿼리가 필요해요. 예: /api/weather?city=seoul' });

    const city = CITIES.find((c) => c.id === cityId);
    if (!city) return res.status(404).json({ success: false, message: `지원하지 않는 도시예요: ${cityId}` });

    if (!API_KEY) {
      return res.status(500).json({ success: false, message: '서버에 OPENWEATHER_API_KEY 가 설정되지 않았어요.' });
    }

    const data = await getWeather(city);
    res.json({ success: true, data });
  } catch (err) {
    if (err instanceof ApiError) return res.status(err.status).json({ success: false, message: err.message });
    console.error(err);
    res.status(500).json({ success: false, message: '날씨 정보를 불러오지 못했어요.' });
  }
});

// 없는 API 경로는 HTML 대신 JSON 404
app.use('/api', (_req, res) => {
  res.status(404).json({ success: false, message: 'API 경로를 찾을 수 없어요.' });
});

// ── SPA fallback (Express 5 문법) ─────────────
app.get('/{*splat}', (_req, res) => {
  res.sendFile(path.join(__dirname, 'index.html'));
});

// ── Error handler ────────────────────────────
app.use((err, _req, res, _next) => {
  console.error(err);
  res.status(500).json({ success: false, message: 'Internal server error' });
});

// ── Startup & export ─────────────────────────
if (require.main === module) {
  app.listen(PORT, () => {
    console.log(`Server running on http://localhost:${PORT}`);
    if (!API_KEY) console.warn('⚠️  OPENWEATHER_API_KEY 가 없어요. .env 파일을 확인하세요.');
  });
}
module.exports = app;
