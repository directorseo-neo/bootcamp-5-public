# 장면 이미지 생성: Seedream 5.5 (본편) + Nano Banana 3 (비교 테스트)
. "$PSScriptRoot\fal.ps1"
$Out = Join-Path $PSScriptRoot '..\images'
$Size = @{ width = 1080; height = 1920 }
$NoText = ' No text, no letters, no logos, no watermark.'

$prompts = [ordered]@{
  's1_model' = 'Photorealistic high-end beauty portrait of a Korean woman in her mid-20s, long dark brown hair with soft see-through bangs, natural dewy glass skin, a bright genuine smile showing natural-looking white straight front teeth, head slightly tilted, wearing a soft light gray knit top, seamless pale lavender-gray studio backdrop, soft diffused beauty lighting, shot on 85mm lens, shallow depth of field. Vertical 9:16 composition, face in the upper half of the frame, calm empty background in the lower third. Premium cosmetic dental clinic advertisement.'
  's2_thin' = 'Extreme macro product photograph of a single ultra-thin translucent porcelain dental veneer shell held upright by fine stainless steel tweezers entering from the right side, the veneer edge so thin that light passes through it, dark warm chocolate-brown gradient background, soft rim light, faint haze, luxury product photography. Vertical 9:16 composition, the veneer centered in the upper two-thirds, dark empty space in the lower third.'
  's3_clear' = 'Macro photograph of a single translucent ceramic dental veneer standing upright on a smooth glossy white surface, soft natural window light from behind making it glow, subtle internal layered structure like natural tooth enamel, soft mirror reflection on the surface, airy bright white and pale gray tones, very shallow depth of field. Vertical 9:16 composition, the veneer in the upper half, soft bright empty space in the lower third.'
  's4_handmade' = 'A 2x2 grid of four square product photographs separated by thin white gutters, each showing one glossy white porcelain dental veneer: top-left on dark textured concrete with a dramatic diagonal shadow, top-right on white Carrara marble, bottom-left on natural beige linen fabric, bottom-right on gray felt under hard light. Consistent premium macro lighting, handcrafted luxury feel. The grid fills the upper two-thirds of a vertical 9:16 frame on a light gray background, the lower third is plain light gray.'
}

$log = @{}
foreach ($name in $prompts.Keys) {
  Write-Host "Seedream: $name"
  $r = Invoke-Fal 'bytedance/seedream/v5.5/text-to-image' @{ prompt = $prompts[$name] + $NoText; image_size = $Size; output_format = 'png' }
  $url = $r.images[0].url
  Save-Url $url (Join-Path $Out "$name.png") | Out-Null
  $log[$name] = $url
}

# s5: s1 과 같은 인물로 클로징 컷 (일관성을 위해 편집 모델 사용)
Write-Host 'Seedream edit: s5_closing'
$r = Invoke-Fal 'bytedance/seedream/v5.5/edit' @{
  prompt = 'The same woman, same hair, same outfit and same studio backdrop. She now looks straight into the camera with a warm confident smile showing natural white teeth, one hand lightly touching her chin. Keep photorealistic beauty lighting. Vertical 9:16, face in the upper half, empty lower third.' + $NoText
  image_urls = @($log['s1_model']); image_size = $Size; output_format = 'png' }
$log['s5_closing'] = $r.images[0].url
Save-Url $log['s5_closing'] (Join-Path $Out 's5_closing.png') | Out-Null

# Nano Banana 3 비교 테스트 (s1, s4 같은 프롬프트)
foreach ($name in @('s1_model', 's4_handmade')) {
  Write-Host "Nano Banana 3: $name"
  $r = Invoke-Fal 'google/nano-banana-3' @{ prompt = $prompts[$name] + $NoText; aspect_ratio = '9:16'; resolution = '2K'; output_format = 'png'; num_images = 1 }
  $log["nb3_$name"] = $r.images[0].url
  Save-Url $r.images[0].url (Join-Path $Out "nb3_$name.png") | Out-Null
}

$log | ConvertTo-Json | Set-Content -Encoding utf8 (Join-Path $Out 'urls.json')
Write-Host 'done'
