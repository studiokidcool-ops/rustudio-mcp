# RuStudio MCP — GeminiChat.lua v2.8 (Team / Solo) — ป้องกันการแกะโค้ด

ปลั๊กอิน Roblox Studio / RuStudio สำหรับเชื่อมกับเซิร์ฟเวอร์ MCP ออนไลน์ (ไม่ต้องใช้ Termux / cloudflared)

มีให้เลือก **2 แบบ** ใช้ URL MCP เดิมได้เหมือนกันทั้งคู่ (รหัสเชื่อมต่อถูกฝังแบบเข้ารหัสไว้ในไฟล์ปลั๊กอินแล้ว):
- **แบบทีม (Team)** — สำหรับทีม AI หลายตัว (Claude + GPT + Gemini + Manus) มีกระดานทีม `_AI_Team_Board`, Two-way Pipeline, Memory กลาง
- **แบบเดียว (Solo)** — สำหรับ AI ตัวเดียว ทำงานจบในแชตเดียว ไม่มีกระดานทีม/ไปป์ไลน์รบกวน

## ดาวน์โหลด
- [GeminiChat-Team.lua](https://raw.githubusercontent.com/studiokidcool-ops/rustudio-mcp/main/GeminiChat-Team.lua) — ปลั๊กอินแบบทีม
- [GeminiChat-Solo.lua](https://raw.githubusercontent.com/studiokidcool-ops/rustudio-mcp/main/GeminiChat-Solo.lua) — ปลั๊กอินแบบเดียว
- [GeminiChat.lua](https://raw.githubusercontent.com/studiokidcool-ops/rustudio-mcp/main/GeminiChat.lua) — ชื่อเดิม (เนื้อหาเดียวกับแบบทีม)

## วิธีติดตั้ง
1. ดาวน์โหลดไฟล์ v2.8 ที่ต้องการ (Team หรือ Solo) — **ต้องใช้ไฟล์ v2.8 ขึ้นไปเท่านั้น** ปลั๊กอินเวอร์ชันเก่าที่ใช้รหัสเดิมจะเชื่อมต่อเซิร์ฟเวอร์ไม่ได้แล้ว
2. ห้ามแก้ไขโค้ดในไฟล์ปลั๊กอิน (ไฟล์ถูกป้องกันด้วย VM obfuscation หลายชั้น) — วางไฟล์ในโฟลเดอร์ `Plugins` ของ Roblox Studio / RuStudio แล้วรีสตาร์ตแอป
   หรือสร้าง Script ชื่อ `GeminiChat` ใน Explorer วางโค้ดทั้งหมด แล้วคลิกขวา → Save as Local Plugin...
3. เปิด **Game Settings → Security → Allow HTTP Requests**
4. ไปที่แท็บ **Plugins → My MCP Team / My MCP Solo → กด Connect** (Output ต้องขึ้น `MyMCP (team): เปิด` หรือ `MyMCP (solo): เปิด`)
5. นำ MCP URL ของเซิร์ฟเวอร์ไปใส่ในแอป AI (Gemini / Claude / ChatGPT) — URL เดิมยังใช้ได้เหมือนเดิม และไม่ได้ใส่ไว้ใน repo นี้

## ไฮไลต์ v2.8 — กันแกะโค้ด (VM Obfuscation) + เก็บข้อมูลสำคัญไว้ฝั่งเซิร์ฟเวอร์
- ปลั๊กอิน Team / Solo ถูก build ผ่าน VM obfuscation หลายชั้น (ซ่อนสตริง/ตัวเลข/ชื่อตัวแปร/โครงสร้างโค้ด) ทำให้อ่านหรือแก้ไขโค้ดตรง ๆ ไม่ได้
- รหัสลับทั้งหมด (รหัสปลั๊กอิน, รหัส MCP, รหัสแอปจับหน้าจอ) ถูกย้ายไปเก็บเป็น **Cloudflare Worker Secrets** ไม่มีอยู่ในโค้ดเซิร์ฟเวอร์หรือ repo สาธารณะ
- **เปลี่ยนรหัสปลั๊กอินเป็นรหัสใหม่แล้ว** ปลั๊กอินเก่าทั้งหมดที่แจกไปก่อนหน้าจะใช้ไม่ได้ ต้องดาวน์โหลดไฟล์ v2.8 ใหม่จากลิงก์ด้านบน (URL ของ MCP เดิมใช้ได้ปกติ)
- ไฟล์ปลั๊กอินที่แจกเป็นไฟล์เดียวจบ (minified + obfuscated) ไม่มีข้อความ URL/รหัส/ชื่อเครื่องมือให้เห็นแบบ plaintext

## ไฮไลต์ v2.7 — บอท Discord ประจำเซิร์ฟเวอร์ + นับผู้ใช้ปลั๊กอินออนไลน์
- ปลั๊กอินส่งรหัสเซสชัน `X-Client` ไปกับทุกคำขอ เพื่อให้เซิร์ฟเวอร์นับจำนวนผู้ใช้ปลั๊กอินที่ออนไลน์อยู่ได้
- บอท Discord ในเซิร์ฟเวอร์ออนไลน์ในห้องเสียงเป้าหมาย ออก/เข้าใหม่ทุก 5 นาที และอัปเดตสถานะโปรไฟล์เป็น `ผู้ใช้ปลั๊กอิน N คน • เซิร์ฟเวอร์ออนไลน์ • สมาชิก M คน`
- เครื่องมือทั้งหมดยังเหมือนเดิม (ทำงานร่วมกับปลั๊กอิน v2.8)

## ไฮไลต์ v2.6 — ตรวจงานตัวเองในโหมด Edit (ไม่ต้องกด Play)
AI วางของในแมพแล้วตรวจผ่านจอได้ทันที:
- `preview_vfx(path, time, position?, density?)` — อบภาพนิ่งของ VFX (ParticleEmitter / Beam / Trail / PointLight / Fire / Smoke / Sparkles) ณ เวลา `time` วินาที ไปไว้ใน `Workspace._MCPPreview`
- `preview_animation(animation, time, position?, facing?, source?)` — สร้างหุ่น R6 หรือ clone rig เดิม (R6/R15) ใส่ท่า Pose จาก `KeyframeSequence` ณ เวลาที่กำหนด (interpolate ระหว่างคีย์เฟรม) ไปไว้ใน `Workspace._MCPPreview` — ตรวจ “หุ่นเล่นท่า” ได้โดยไม่ต้องกด Play
- `focus_camera(path, yaw?, elevation?, distance?, fov?)` — จัดกล้อง fit อัตโนมัติ หมุนดูหลายมุมของ preview
- `clear_preview(name? / kind?)` — ลบ preview ชั่วคราวเมื่อตรวจเสร็จ
- `get_studio_state` รายงานโหมด Edit/Play, จำนวน Part, รายชื่อ preview และรุ่นปลั๊กอิน (team/solo)

ลำดับตรวจงานที่แนะนำ: สร้าง → `get_logs` → `preview_vfx` / `preview_animation` หลายเวลา → `focus_camera` → `take_screenshot` → แก้ → ตรวจซ้ำ → `clear_preview` (กด Play + `capture_frames` เฉพาะที่ต้องดูสคริปต์/SFX/UI โต้ตอบจริง)

## เครื่องมือใน Studio ที่ปลั๊กอินรองรับ
`create_part`, `create_model`, `create_animation`, `create_script`, `list_map`, `read_script`, `run_luau`, `undo`, `get_logs`, `get_selection`, `select_objects`, `focus_camera`, `create_instance`, `set_lighting`, `raycast_view`, `get_studio_state`, `preview_vfx`, `preview_animation`, `clear_preview`

เครื่องมือฝั่งเซิร์ฟเวอร์ (ไม่ต้องใช้ปลั๊กอินเพิ่ม): Memory (`memory_get/save/delete`), Team Board (`team_checkin`, `board_post/read/sync`, `team_task_update`, `team_handoff`, `team_finish`, `team_set_quota_threshold`), Review (`review_handoff/reply/inbox`), Pipeline (`pipeline_submit/status/review/submit_code/cancel`), Skills (`list_skills`, `get_skill`, `list_vfx_pack`, `get_art_rules`), ตรวจสอบผ่านจอ (`take_screenshot`, `capture_frames`, `get_screen_ui`, `tap_screen`, `long_press_screen`, `swipe_screen`, `type_text_screen`, `press_key`, `wait_ms`)
