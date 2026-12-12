// ── Module imports ───────────────────────────
const express = require('express');
const path = require('path');
const fs = require('fs');

// ── Env loading ──────────────────────────────
// 로컬: 이 폴더 또는 저장소 루트의 .env 에서 FAL_KEY 를 읽는다.
// Vercel: 대시보드 환경변수(process.env)를 그대로 쓴다.
function loadEnv() {
  const candidates = [path.join(__dirname, '.env'), path.join(__dirname, '..', '..', '..', '.env')];
  for (const file of candidates) {
    if (!fs.existsSync(file)) continue;
    for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
      const m = line.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)\s*$/);
      if (!m || process.env[m[1]]) continue; // '=' 없는 줄은 무시
      process.env[m[1]] = m[2].replace(/^['"]|['"]$/g, '');
    }
  }
}
loadEnv();

// ── App init & config ────────────────────────
const app = express();
const PORT = process.env.PORT || 3000;
const FAL_KEY = (process.env.FAL_KEY || '').trim();
const FAL_MODEL = 'fal-ai/flux-pro/kontext';
const MAX_IMAGE_BYTES = 4 * 1024 * 1024; // Vercel 요청 한도(4.5MB) 안쪽

const STYLE_PROMPTS = {
  classic:
    'Transform this photo into a handmade claymation character, soft plasticine clay with visible fingerprints and sculpting marks, rounded chunky features, warm studio lighting, shallow depth of field, 3D clay render',
  pastel:
    'Transform this photo into a cute 3D clay figure made of soft pastel-colored play dough, smooth matte surface, rounded cute proportions, gentle soft lighting, pastel background, 3D clay render',
  stopmotion:
    'Transform this photo into a stop-motion animation clay puppet, plasticine textures, handcrafted miniature set background, cinematic warm lighting, film still from a claymation movie',
  figure:
    'Transform this photo into a glossy 3D vinyl toy figure, smooth shiny plastic surface, big rounded head, collectible designer toy style, clean studio lighting, product photo',
};

// ── In-memory store ──────────────────────────
// 최근 생성 기록(메타데이터만, 이미지 본문은 저장하지 않음)
const generations = [];
let nextId = 1;

// ── Middleware ───────────────────────────────
app.use(express.json({ limit: '6mb' }));

// 정적 파일은 index.html 하나만 공개 (server.js·package.json 노출 방지)
app.get('/', (_req, res) => res.sendFile(path.join(__dirname, 'index.html')));

// ── API routes ───────────────────────────────
app.get('/api/health', (_req, res) => {
  res.json({ success: true, data: { falConfigured: Boolean(FAL_KEY), model: FAL_MODEL } });
});

app.get('/api/generations', (_req, res) => {
  res.json({ success: true, data: generations.slice(-20).reverse() });
});

app.post('/api/generate', async (req, res) => {
  try {
    if (!FAL_KEY) {
      return res.status(500).json({ success: false, message: '서버에 FAL_KEY가 설정되지 않았어요.' });
    }

    const { image, style = 'classic', strength = 70 } = req.body || {};
    if (typeof image !== 'string' || !/^data:image\/(png|jpe?g|webp);base64,/.test(image)) {
      return res.status(400).json({ success: false, message: '이미지(data URL)가 필요해요.' });
    }
    if (Buffer.byteLength(image) > MAX_IMAGE_BYTES * 1.37) {
      return res.status(400).json({ success: false, message: '이미지가 너무 커요. 4MB 이하로 줄여주세요.' });
    }
    if (!STYLE_PROMPTS[style]) {
      return res.status(400).json({ success: false, message: '알 수 없는 스타일이에요.' });
    }
    const s = Math.min(100, Math.max(10, Number(strength) || 70));

    // 강도 → 프롬프트 수식어 + guidance_scale(2~5)
    const keep = s < 50 ? ' Keep the original composition and likeness very close to the photo.' : ' Keep the person recognizable.';
    const prompt = STYLE_PROMPTS[style] + keep;
    const guidance = Number((2 + (s / 100) * 3).toFixed(1));

    const falRes = await fetch(`https://fal.run/${FAL_MODEL}`, {
      method: 'POST',
      headers: { Authorization: `Key ${FAL_KEY}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        prompt,
        image_url: image,
        guidance_scale: guidance,
        num_images: 1,
        output_format: 'jpeg',
        safety_tolerance: '2',
      }),
      signal: AbortSignal.timeout(120_000),
    });

    const falJson = await falRes.json().catch(() => ({}));
    if (!falRes.ok) {
      console.error('[fal] error', falRes.status, JSON.stringify(falJson).slice(0, 500));
      const status = falRes.status === 401 || falRes.status === 403 ? 502 : falRes.status === 422 ? 400 : 502;
      const message =
        falRes.status === 401 || falRes.status === 403
          ? 'Fal API 키가 올바르지 않아요.'
          : falRes.status === 422
          ? '이 사진으로는 생성할 수 없어요. 다른 사진을 써 주세요.'
          : '이미지 생성 서비스에서 오류가 났어요. 잠시 후 다시 시도해 주세요.';
      return res.status(status).json({ success: false, message });
    }

    const url = falJson.images && falJson.images[0] && falJson.images[0].url;
    if (!url) {
      return res.status(502).json({ success: false, message: '생성 결과가 비어 있어요.' });
    }
    if (falJson.has_nsfw_concepts && falJson.has_nsfw_concepts[0]) {
      return res.status(400).json({ success: false, message: '안전 필터에 걸렸어요. 다른 사진을 써 주세요.' });
    }

    // 결과를 data URL로 바꿔 돌려준다 → 브라우저에서 비교·저장이 CORS 없이 동작
    const imgRes = await fetch(url, { signal: AbortSignal.timeout(60_000) });
    if (!imgRes.ok) throw new Error(`result download failed: ${imgRes.status}`);
    const mime = imgRes.headers.get('content-type') || 'image/jpeg';
    const b64 = Buffer.from(await imgRes.arrayBuffer()).toString('base64');

    const record = { id: nextId++, style, strength: s, model: FAL_MODEL, createdAt: new Date().toISOString() };
    generations.push(record);
    if (generations.length > 100) generations.shift();

    res.json({ success: true, data: { ...record, image: `data:${mime};base64,${b64}` } });
  } catch (err) {
    console.error('[generate]', err.message);
    const timeout = err.name === 'TimeoutError';
    res.status(timeout ? 504 : 500).json({
      success: false,
      message: timeout ? '생성 시간이 너무 오래 걸려요. 다시 시도해 주세요.' : '서버 오류가 발생했어요.',
    });
  }
});

// 없는 API 경로
app.use('/api', (_req, res) => res.status(404).json({ success: false, message: 'Not found' }));

// ── SPA fallback (Express 5 문법) ─────────────
app.get('/{*splat}', (_req, res) => res.sendFile(path.join(__dirname, 'index.html')));

// ── Error handler ────────────────────────────
app.use((err, _req, res, _next) => {
  if (err.type === 'entity.too.large') {
    return res.status(413).json({ success: false, message: '이미지가 너무 커요.' });
  }
  console.error(err);
  res.status(500).json({ success: false, message: 'Internal server error' });
});

// ── Startup & export ─────────────────────────
if (require.main === module) {
  app.listen(PORT, () => {
    console.log(`Server running on http://localhost:${PORT}`);
    if (!FAL_KEY) console.warn('⚠️  FAL_KEY가 없어요. .env를 확인하세요.');
  });
}
module.exports = app;
