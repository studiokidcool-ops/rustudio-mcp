# RuStudio MCP — GeminiChat.lua

ปลั๊กอิน Roblox Studio / RuStudio สำหรับเชื่อมกับเซิร์ฟเวอร์ MCP ออนไลน์ (ไม่ต้องใช้ Termux / cloudflared)

## ดาวน์โหลด
- [GeminiChat.lua](https://raw.githubusercontent.com/studiokidcool-ops/rustudio-mcp/main/GeminiChat.lua)

## วิธีติดตั้ง
1. ดาวน์โหลด `GeminiChat.lua` (ไม่ต้องแก้ URL หรือ TOKEN ในไฟล์)
2. วางไฟล์ในโฟลเดอร์ `Plugins` ของ Roblox Studio / RuStudio แล้วรีสตาร์ตแอป
   หรือสร้าง Script ชื่อ `GeminiChat` ใน Explorer วางโค้ดทั้งหมด แล้วคลิกขวา → Save as Local Plugin...
3. เปิด **Game Settings → Security → Allow HTTP Requests**
4. ไปที่แท็บ **Plugins → My MCP → กด Connect** (Output ต้องขึ้น `MyMCP: เปิด`)
5. นำ MCP URL ของเซิร์ฟเวอร์ไปใส่ในแอป AI (Gemini / Claude) — URL เป็นรหัสลับเฉพาะเจ้าของ ไม่ได้ใส่ไว้ใน repo นี้

รองรับ 14 เครื่องมือใน Studio: create_part, create_script, list_map, read_script, run_luau, undo, get_logs, get_selection, select_objects, focus_camera, create_instance, set_lighting, raycast_view, get_studio_state
