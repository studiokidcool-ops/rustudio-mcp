-- ปลั๊กอิน Roblox Studio / RuStudio: My MCP — ทีม (Team) (GeminiChat.lua)
-- สำหรับใช้กับทีม AI หลายตัว (Claude + GPT + Gemini + Manus): ครบทุกเครื่องมือ + กระดานทีม/ไปป์ไลน์ + preview_vfx / preview_animation
-- เชื่อมต่อกับเซิร์ฟเวอร์ MCP ออนไลน์ถาวร (ไม่ต้องใช้ Termux / cloudflared)
local Http = game:GetService("HttpService")
local CLIENT_ID = Http:GenerateGUID(false) -- รหัสSESSION ของ Studio นี้ ใช้ให้นับจำนวนผู้ใช้ปลั๊กอินออนไลน์
local History = game:GetService("ChangeHistoryService")
local LogService = game:GetService("LogService")
local Selection = game:GetService("Selection")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local URL = "https://rustudio-mcp.serveraiexahub.workers.dev/plugin"
local TOKEN = "NJ1Hu9adwYJHZxLZOeek67Xk" -- รหัสปลั๊กอิน (ห้ามเปลี่ยน)
local MODE = "team" -- "team" = ปลั๊กอินแบบทีม (หลาย AI) | "solo" = ปลั๊กอินแบบเดียว (AI ตัวเดียว)
local BACKUP_TERRAIN = true -- เปลี่ยนเป็น false ถ้าแมพใหญ่แล้วหน่วงตอนแก้ของ

local button = plugin:CreateToolbar(MODE == "solo" and "My MCP Solo" or "My MCP Team"):CreateButton("Connect", MODE == "solo" and "เชื่อมกับ AI เดียว" or "เชื่อมกับทีม AI", "")
local on = false

-- ดัก Log จาก LogService สำหรับเครื่องมือ get_logs
local recentLogs = {}
LogService.MessageOut:Connect(function(msg, msgType)
	table.insert(recentLogs, "[" .. os.date("%H:%M:%S") .. " " .. msgType.Name .. "] " .. tostring(msg))
	if #recentLogs > 100 then
		table.remove(recentLogs, 1)
	end
end)

local R6_PARENTS = {
	Torso = "HumanoidRootPart",
	Head = "Torso",
	["Left Arm"] = "Torso",
	["Right Arm"] = "Torso",
	["Left Leg"] = "Torso",
	["Right Leg"] = "Torso",
}

local function find(path)
	if not path or path == "" then return workspace end
	local obj = game
	for name in string.gmatch(path, "[^%.]+") do
		if obj ~= game or name ~= "game" then
			if obj == game then
				if name == "Workspace" or name == "workspace" then
					obj = workspace
				else
					local ok, svc = pcall(function() return game:GetService(name) end)
					if ok and svc then
						obj = svc
					else
						obj = obj:FindFirstChild(name)
					end
				end
			else
				obj = obj:FindFirstChild(name)
			end
			if not obj then error("not found: " .. path) end
		end
	end
	return obj
end

local function describe(o)
	local t = o.Name .. " [" .. o.ClassName .. "]"
	if o:IsA("BasePart") then
		t ..= " pos=(" .. tostring(o.Position) .. ") size=(" .. tostring(o.Size) .. ") color=#" .. o.Color:ToHex()
	elseif #o:GetChildren() > 0 then
		t ..= " children=" .. #o:GetChildren()
	end
	return t
end

local function runLuau(code)
	local source = "return function()\n" .. code .. "\nend"
	local module
	local ok, chunk = pcall(function()
		return assert(loadstring(source))()
	end)
	if not ok then
		module = Instance.new("ModuleScript")
		module.Source = source
		chunk = require(module)
	end
	local result = chunk()
	if module then module:Destroy() end
	return result == nil and "done" or tostring(result)
end

local function vec3(v, default)
	if not v then return default or Vector3.zero end
	return Vector3.new(v.x or 0, v.y or 0, v.z or 0)
end

local function createModel(a)
	local parent = a.folder and find(a.folder) or workspace
	local model = Instance.new("Model")
	model.Name = a.name or "NewModel"
	local firstPart = nil
	local createdParts = {}

	for _, info in ipairs(a.parts or {}) do
		local className = info.class or "Part"
		local p = Instance.new(className)
		p.Name = info.name or className
		if className == "Part" and info.shape then
			p.Shape = Enum.PartType[info.shape]
		end
		p.Size = vec3(info.size, Vector3.new(1, 1, 1))
		local pos = vec3(info.pos, Vector3.zero)
		local rot = vec3(info.rot, Vector3.zero)
		p.CFrame = CFrame.new(pos) * CFrame.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z))

		if info.color then
			p.Color = Color3.fromRGB(info.color.r or 160, info.color.g or 160, info.color.b or 160)
		end
		if info.material and Enum.Material[info.material] then
			p.Material = Enum.Material[info.material]
		end
		if info.transparency ~= nil then p.Transparency = info.transparency end
		if info.reflectance ~= nil then p.Reflectance = info.reflectance end
		p.Anchored = (info.anchored == nil) and true or info.anchored
		p.CanCollide = (info.can_collide == nil) and true or info.can_collide

		if info.mesh then
			local m = Instance.new("SpecialMesh")
			if info.mesh.type and Enum.MeshType[info.mesh.type] then
				m.MeshType = Enum.MeshType[info.mesh.type]
			end
			if info.mesh.scale then m.Scale = vec3(info.mesh.scale, Vector3.new(1, 1, 1)) end
			if info.mesh.mesh_id then m.MeshId = info.mesh.mesh_id end
			if info.mesh.texture_id then m.TextureId = info.mesh.texture_id end
			m.Parent = p
		end

		p.Parent = model
		if not firstPart then firstPart = p end
		table.insert(createdParts, p)
	end

	if firstPart then
		model.PrimaryPart = firstPart
		if a.weld then
			for i = 2, #createdParts do
				local w = Instance.new("WeldConstraint")
				w.Part0 = firstPart
				w.Part1 = createdParts[i]
				w.Parent = firstPart
			end
		end
	end

	model.Parent = parent
	return "created model " .. model.Name .. " (" .. #createdParts .. " parts)"
end

local function createAnimation(a)
	local target = a.target and find(a.target) or game:GetService("ServerStorage")
	local seq = Instance.new("KeyframeSequence")
	seq.Name = a.name or "NewAnimation"
	seq.Loop = (a.loop == nil) and true or a.loop
	if a.priority and Enum.AnimationPriority[a.priority] then
		seq.Priority = Enum.AnimationPriority[a.priority]
	end

	local kfCount = 0
	for _, kfData in ipairs(a.keyframes or {}) do
		local kf = Instance.new("Keyframe")
		kf.Time = kfData.time or 0
		kf.Name = "Keyframe_" .. tostring(kf.Time)
		kfCount += 1

		local poseMap = {}
		local parentMap = {}

		for _, pd in ipairs(kfData.poses or {}) do
			local pose = Instance.new("Pose")
			pose.Name = pd.part
			local pos = vec3(pd.pos, Vector3.zero)
			local rot = vec3(pd.rot, Vector3.zero)
			pose.CFrame = CFrame.new(pos) * CFrame.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z))
			if pd.easing_style and Enum.PoseEasingStyle[pd.easing_style] then
				pose.EasingStyle = Enum.PoseEasingStyle[pd.easing_style]
			end
			if pd.easing_direction and Enum.PoseEasingDirection[pd.easing_direction] then
				pose.EasingDirection = Enum.PoseEasingDirection[pd.easing_direction]
			end
			poseMap[pd.part] = pose
			parentMap[pd.part] = pd.parent or R6_PARENTS[pd.part]
		end

		for name, pose in pairs(poseMap) do
			local pName = parentMap[name]
			if pName and poseMap[pName] then
				pose.Parent = poseMap[pName]
			else
				pose.Parent = kf
			end
		end

		kf.Parent = seq
	end

	seq.Parent = target
	return "created animation " .. seq.Name .. " (" .. kfCount .. " keyframes) in " .. target:GetFullName()
end

local SERVICES = {"Workspace", "Lighting", "ReplicatedStorage", "ServerScriptService",
	"ServerStorage", "StarterGui", "StarterPack"}
local backups, lastTool = {}, nil

local function items(service)
	local list = {}
	for _, c in game:GetService(service):GetChildren() do
		if c.Archivable and not c:IsA("Terrain") and not c:IsA("Camera") and c.Name ~= "_MCPPreview" then
			table.insert(list, c)
		end
	end
	return list
end

local function backup()
	local b = {}
	for _, name in SERVICES do
		b[name] = {}
		for _, c in items(name) do
			table.insert(b[name], c:Clone())
		end
	end
	if BACKUP_TERRAIN then
		local ok, err = pcall(function()
			b.terrain = workspace.Terrain:CopyRegion(workspace.Terrain.MaxExtents)
		end)
		if not ok then warn("MyMCP: สำรอง Terrain ไม่ได้", err) end
	end
	table.insert(backups, b)
	if #backups > 10 then table.remove(backups, 1) end
end

local function undo()
	local b = table.remove(backups)
	if not b then return "ERROR: no backup" end
	for _, name in SERVICES do
		for _, c in items(name) do
			pcall(c.Destroy, c)
		end
		for _, c in b[name] do
			c.Parent = game:GetService(name)
		end
	end
	if b.terrain then
		workspace.Terrain:Clear()
		workspace.Terrain:PasteRegion(b.terrain, workspace.Terrain.MaxExtents.Min, true)
	end
	return "restored. backups left: " .. #backups
end

-- ===== โหมด Edit: ตัวอย่าง VFX / หุ่นเล่นท่า สำหรับให้ AI ตรวจงานผ่านจอโดยไม่ต้องกด Play =====
local PREVIEW_FOLDER_NAME = "_MCPPreview"
local MAX_PREVIEW_PARTS = 240

local function prop(obj, name, default)
	local ok, v = pcall(function() return obj[name] end)
	if ok and v ~= nil then return v end
	return default
end

local function previewFolder()
	local folder = workspace:FindFirstChild(PREVIEW_FOLDER_NAME)
	if not folder or not folder:IsA("Folder") then
		folder = Instance.new("Folder")
		folder.Name = PREVIEW_FOLDER_NAME
		folder.Parent = workspace
	end
	return folder
end

local function hashRand(n)
	local x = math.sin(n * 12.9898 + 78.233) * 43758.5453
	return x - math.floor(x)
end

local function sampleNumber(seq, k)
	if not seq then return 1 end
	local ok, kps = pcall(function() return seq.Keypoints end)
	if not ok or not kps or #kps == 0 then
		local ok2, val = pcall(function() return seq.Value end)
		if ok2 and typeof(val) == "number" then return val end
		return 1
	end
	k = math.clamp(k, 0, 1)
	if k <= kps[1].Time then return kps[1].Value end
	for i = 1, #kps - 1 do
		local a, b = kps[i], kps[i + 1]
		if k <= b.Time then
			local span = b.Time - a.Time
			local alpha = span <= 0 and 0 or (k - a.Time) / span
			return a.Value + (b.Value - a.Value) * alpha
		end
	end
	return kps[#kps].Value
end

local function sampleColor(seq, k)
	if not seq then return Color3.new(1, 1, 1) end
	local ok, kps = pcall(function() return seq.Keypoints end)
	if not ok or not kps or #kps == 0 then
		local ok2, val = pcall(function() return seq.Value end)
		if ok2 and typeof(val) == "Color3" then return val end
		return Color3.new(1, 1, 1)
	end
	k = math.clamp(k, 0, 1)
	if k <= kps[1].Time then return kps[1].Value end
	for i = 1, #kps - 1 do
		local a, b = kps[i], kps[i + 1]
		if k <= b.Time then
			local span = b.Time - a.Time
			local alpha = span <= 0 and 0 or (k - a.Time) / span
			local c1, c2 = a.Value, b.Value
			return Color3.new(
				c1.R + (c2.R - c1.R) * alpha,
				c1.G + (c2.G - c1.G) * alpha,
				c1.B + (c2.B - c1.B) * alpha
			)
		end
	end
	return kps[#kps].Value
end

local function seqMinMax(range, defaultMin, defaultMax)
	if not range then return defaultMin or 1, defaultMax or defaultMin or 1 end
	local ok, mn, mx = pcall(function() return range.Min, range.Max end)
	if ok and type(mn) == "number" and type(mx) == "number" then return mn, mx end
	return defaultMin or 1, defaultMax or defaultMin or 1
end

local function emitOriginCFrame(obj, delta)
	local parent = obj.Parent
	local cf
	if parent and parent:IsA("Attachment") then
		local ok, wcf = pcall(function() return parent.WorldCFrame end)
		if ok and wcf then cf = wcf end
	elseif parent and parent:IsA("BasePart") then
		cf = parent.CFrame
	end
	if not cf then cf = CFrame.new() end
	return delta * cf
end

local NORMAL_DIRS = {
	Top = Vector3.new(0, 1, 0),
	Bottom = Vector3.new(0, -1, 0),
	Left = Vector3.new(-1, 0, 0),
	Right = Vector3.new(1, 0, 0),
	Front = Vector3.new(0, 0, -1),
	Back = Vector3.new(0, 0, 1),
}

local function newPreviewModel(root, name, kind, sourcePath, time)
	local existing = root:FindFirstChild(name)
	if existing then existing:Destroy() end
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("MCPPreview", kind)
	model:SetAttribute("PreviewSource", tostring(sourcePath or ""))
	model:SetAttribute("PreviewTime", time or 0)
	return model
end

local function previewVfx(a)
	local src = find(a.path)
	local root = previewFolder()
	local pname = a.name or ("VFX_" .. src.Name)
	local t = tonumber(a.time) or 0.25
	if t < 0 then t = 0 end
	local model = newPreviewModel(root, pname, "VFX", a.path, t)

	local offset
	if a.position then
		offset = vec3(a.position, Vector3.zero)
	elseif a.x or a.y or a.z then
		offset = Vector3.new(a.x or 0, a.y or 0, a.z or 0)
	end

	local pivotPos = Vector3.zero
	local okPivot, pv = pcall(function()
		if src:IsA("BasePart") then return src.Position end
		local cf = src:GetPivot()
		return cf.Position
	end)
	if okPivot and pv then pivotPos = pv end
	local delta = CFrame.new()
	if offset then
		delta = CFrame.new(offset - pivotPos)
	end

	local stats = { particles = 0, beams = 0, trails = 0, lights = 0, cloned = 0, total = 0, capped = false }
	local firstPart = nil
	local density = tonumber(a.density) or 1
	if density < 0.2 then density = 0.2 end
	if density > 3 then density = 3 end

	local function addPart(p)
		if stats.total >= MAX_PREVIEW_PARTS then
			stats.capped = true
			p:Destroy()
			return nil
		end
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		stats.total += 1
		if not firstPart then firstPart = p end
		return p
	end

	local function addBlob(pos, size, color, tr, stretchDir)
		size = math.max(tonumber(size) or 0.2, 0.06)
		local p = Instance.new("Part")
		p.Name = "P"
		p.Material = Enum.Material.Neon
		p.Color = color
		p.Transparency = tr
		p.Size = Vector3.new(size, size, size)
		if stretchDir and stretchDir.Magnitude > 0.01 then
			p.CFrame = CFrame.lookAt(pos, pos + stretchDir)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Scale = Vector3.new(0.42, 0.42, 2.4)
			mesh.Parent = p
		else
			p.Shape = Enum.PartType.Ball
			p.CFrame = CFrame.new(pos)
		end
		return addPart(p)
	end

	local function addBeamSeg(posA, posB, width, color, tr)
		local len = (posB - posA).Magnitude
		if len < 0.02 then return nil end
		local mid = (posA + posB) * 0.5
		local p = Instance.new("Part")
		p.Name = "Beam"
		p.Material = Enum.Material.Neon
		p.Color = color
		p.Transparency = tr
		p.Size = Vector3.new(math.max(width, 0.08), math.max(width * 0.35, 0.08), len * 1.04)
		p.CFrame = CFrame.lookAt(mid, posB)
		return addPart(p)
	end

	local targets = { src }
	for _, d in ipairs(src:GetDescendants()) do
		table.insert(targets, d)
	end
	local emitIdx = 0

	for _, d in ipairs(targets) do
		local cls = d.ClassName -- ใช้ชื่อคลาสตรง ๆ กันปัญหา IsA กับคลาสที่ RuStudio ไม่มี
		if cls == "ParticleEmitter" then
			emitIdx += 1
			if prop(d, "Enabled", true) ~= false or a.include_disabled then
				local origin = emitOriginCFrame(d, delta)
				local lifetime = prop(d, "Lifetime", NumberRange.new(1, 1))
				local tMin, tMax = seqMinMax(lifetime, 1, 1)
				if tMin > tMax then tMin, tMax = tMax, tMin end
				if tMax <= 0.01 then tMax = 0.01 end
				local rate = tonumber(prop(d, "Rate", 20)) or 0
				local speedRange = prop(d, "Speed", NumberRange.new(5, 5))
				local sMin, sMax = seqMinMax(speedRange, 5, 5)
				local spread = prop(d, "SpreadAngle", Vector2.zero)
				local accel = prop(d, "Acceleration", Vector3.zero)
				local drag = tonumber(prop(d, "Drag", 0)) or 0
				local locked = prop(d, "LockedToPart", false) == true
				local orient = prop(d, "Orientation", nil)
				local orientName = orient and orient.Name or ""
				local isVelParallel = orientName == "VelocityParallel"
				local sizeSeq = prop(d, "Size", NumberSequence.new(1))
				local transSeq = prop(d, "Transparency", NumberSequence.new(0))
				local colorSeq = prop(d, "Color", ColorSequence.new(Color3.new(1, 1, 1)))
				local dirBase = origin:VectorToWorldSpace(NORMAL_DIRS[prop(d, "EmissionDirection", Enum.NormalId.Top).Name] or NORMAL_DIRS.Top)
				local isBurst = rate <= 0
				local count
				if isBurst then
					local emitAttr = tonumber(d:GetAttribute("MCPEmit")) or 12
					count = math.clamp(math.floor(emitAttr * density + 0.5), 1, 40)
				else
					local avgLife = (tMin + tMax) * 0.5
					count = math.clamp(math.floor(rate * avgLife * density + 0.5), 2, 36)
				end

				for i = 1, count do
					local seed = emitIdx * 97.13 + i * 3.71
					local r1 = hashRand(seed)
					local r2 = hashRand(seed + 1.3)
					local r3 = hashRand(seed + 2.7)
					local r4 = hashRand(seed + 4.1)
					local r5 = hashRand(seed + 5.9)
					local life = tMin + (tMax - tMin) * r1
					if isBurst and t > life + 0.0001 then
						-- ตายแล้วที่เวลานี้
					else
						local age
						if isBurst then
							age = t
						else
							age = r2 * math.min(life, t)
						end
						local k = life > 0 and math.clamp(age / life, 0, 1) or 0
						local tr = sampleNumber(transSeq, k)
						if tr < 0.97 then
							local sz = sampleNumber(sizeSeq, k)
							if sz > 0.03 then
								local speed = sMin + (sMax - sMin) * r3
								local dir
								if locked then
									dir = Vector3.zero
								else
									local yaw = math.rad((spread.X or 0) * (r4 - 0.5))
									local pitch = math.rad((spread.Y or 0) * (r5 - 0.5))
									local rot = CFrame.Angles(pitch, yaw, 0)
									dir = rot:VectorToWorldSpace(dirBase)
								end
								local pos
								local vel = Vector3.zero
								if locked then
									pos = origin.Position
								else
									local travel
									if drag > 0.01 then
										travel = speed * (1 - math.exp(-drag * age)) / drag
										vel = dir * (speed * math.exp(-drag * age)) + accel * age
									else
										travel = speed * age
										vel = dir * speed + accel * age
									end
									pos = origin.Position + dir * travel + accel * (0.5 * age * age)
								end
								local color = sampleColor(colorSeq, k)
								local prevTr = math.clamp(tr, 0.05, 0.9)
								addBlob(pos, sz, color, prevTr, isVelParallel and vel or nil)
								stats.particles += 1
							end
						end
					end
				end
			end
		elseif cls == "Beam" then
			if prop(d, "Enabled", true) ~= false then
				local a0 = prop(d, "Attachment0", nil)
				local a1 = prop(d, "Attachment1", nil)
				if a0 and a1 then
					local ok0, p0 = pcall(function() return a0.WorldPosition end)
					local ok1, p1 = pcall(function() return a1.WorldPosition end)
					if ok0 and ok1 and p0 and p1 then
						p0 = delta * p0
						p1 = delta * p1
						local w0 = tonumber(prop(d, "Width0", 1)) or 1
						local w1 = tonumber(prop(d, "Width1", 1)) or 1
						local colorSeq = prop(d, "Color", ColorSequence.new(Color3.new(1, 1, 1)))
						local transSeq = prop(d, "Transparency", NumberSequence.new(0))
						local segs = 8
						for i = 0, segs - 1 do
							local u0, u1 = i / segs, (i + 1) / segs
							local um = (u0 + u1) * 0.5
							local sa = p0 + (p1 - p0) * u0
							local sb = p0 + (p1 - p0) * u1
							local width = w0 + (w1 - w0) * um
							local tr = math.clamp(sampleNumber(transSeq, um), 0.05, 0.9)
							if addBeamSeg(sa, sb, width, sampleColor(colorSeq, um), tr) then
								stats.beams += 1
							end
						end
					end
				end
			end
		elseif cls == "Trail" then
			if prop(d, "Enabled", true) ~= false then
				local a0 = prop(d, "Attachment0", nil)
				local a1 = prop(d, "Attachment1", nil)
				if a0 and a1 then
					local ok0, p0 = pcall(function() return a0.WorldPosition end)
					local ok1, p1 = pcall(function() return a1.WorldPosition end)
					if ok0 and ok1 and p0 and p1 then
						p0 = delta * p0
						p1 = delta * p1
						local colorSeq = prop(d, "Color", ColorSequence.new(Color3.new(1, 1, 1)))
						local wScale = sampleNumber(prop(d, "WidthScale", NumberSequence.new(1)), 0.5)
						local tr = math.clamp(sampleNumber(prop(d, "Transparency", NumberSequence.new(0.2)), 0.2), 0.05, 0.9)
						local segs = 6
						for i = 0, segs - 1 do
							local u0, u1 = i / segs, (i + 1) / segs
							local um = (u0 + u1) * 0.5
							local sa = p0 + (p1 - p0) * u0
							local sb = p0 + (p1 - p0) * u1
							if addBeamSeg(sa, sb, math.max(0.18, 0.5 * wScale), sampleColor(colorSeq, um), tr) then
								stats.trails += 1
							end
						end
					end
				end
			end
		elseif cls == "PointLight" or cls == "SpotLight" or cls == "SurfaceLight" then
			if prop(d, "Enabled", true) ~= false then
				local parent = d.Parent
				local cf
				if parent and parent:IsA("BasePart") then
					cf = parent.CFrame
				elseif parent and parent:IsA("Attachment") then
					local okc, wcf = pcall(function() return parent.WorldCFrame end)
					if okc then cf = wcf end
				end
				if cf then
					local host = Instance.new("Part")
					host.Name = cls .. "_Preview"
					host.Size = Vector3.new(0.2, 0.2, 0.2)
					host.Transparency = 1
					host.CFrame = delta * cf
					if addPart(host) then
						local l = d:Clone()
						l.Name = d.Name
						l.Parent = host
						stats.lights += 1
						if cls == "PointLight" then
							local rng = tonumber(prop(d, "Range", 12)) or 12
							local c = prop(d, "Color", Color3.new(1, 1, 1))
							addBlob(delta * cf.Position, math.clamp(rng * 0.22, 1, 4.5), c, 0.88, nil)
							stats.particles += 1
						end
					end
				end
			end
		elseif cls == "Fire" then
			if prop(d, "Enabled", true) ~= false then
				local origin = emitOriginCFrame(d, delta)
				local size = tonumber(prop(d, "Size", 4)) or 4
				local c1 = prop(d, "Color", Color3.fromRGB(255, 140, 40))
				local c2 = prop(d, "SecondaryColor", Color3.fromRGB(255, 220, 90))
				local n = math.clamp(math.floor(5 * density + 0.5), 2, 8)
				for i = 1, n do
					local r = hashRand(i * 5.71)
					local ph = (t * 1.4 + i / n) % 1
					local pos = origin.Position + Vector3.new((r - 0.5) * size * 0.35, ph * size * 0.45, (hashRand(i * 3.3) - 0.5) * size * 0.35)
					addBlob(pos, size * (0.45 - ph * 0.28) * (0.7 + r * 0.4), (i % 2 == 0) and c1 or c2, 0.2 + ph * 0.55, nil)
					stats.particles += 1
				end
			end
		elseif cls == "Smoke" then
			if prop(d, "Enabled", true) ~= false then
				local origin = emitOriginCFrame(d, delta)
				local size = tonumber(prop(d, "Size", 2)) or 2
				local col = prop(d, "Color", Color3.fromRGB(200, 200, 200))
				local opacity = tonumber(prop(d, "Opacity", 0.3)) or 0.3
				local rise = tonumber(prop(d, "RiseVelocity", 2)) or 2
				local lifeMin, lifeMax = seqMinMax(prop(d, "Lifetime", NumberRange.new(2, 4)), 2, 4)
				local n = math.clamp(math.floor(5 * density + 0.5), 1, 7)
				for i = 1, n do
					local r = hashRand(i * 7.13)
					local life = lifeMin + (lifeMax - lifeMin) * r
					local age = (t + i * 0.37) % math.max(life, 0.1)
					local ph = age / math.max(life, 0.1)
					local pos = origin.Position + Vector3.new(math.sin(age * 1.7 + i) * 0.4, age * rise, math.cos(age * 1.3 + i) * 0.4)
					local tr = math.clamp(1 - opacity * (1 - ph * 0.7), 0.15, 0.92)
					addBlob(pos, size * (0.7 + ph * 0.8), col, tr, nil)
					stats.particles += 1
				end
			end
		elseif cls == "Sparkles" then
			if prop(d, "Enabled", true) ~= false then
				local origin = emitOriginCFrame(d, delta)
				local size = tonumber(prop(d, "SparkleSize", 0.4)) or 0.4
				local col = prop(d, "SparkleColor", Color3.fromRGB(255, 230, 120))
				for i = 1, 6 do
					local r1 = hashRand(i * 2.31 + t)
					local r2 = hashRand(i * 4.73 + t)
					local r3 = hashRand(i * 6.19 + t)
					local pos = origin.Position + Vector3.new((r1 - 0.5) * 3, (r2 - 0.5) * 3, (r3 - 0.5) * 3)
					addBlob(pos, size * (0.7 + r1 * 0.8), col, 0.15 + r2 * 0.3, nil)
					stats.particles += 1
				end
			end
		end
	end

	-- ไม่พบ emitter/beam/light เลย: ถ้าเป็น VFX ที่ทำจาก Part ล้วน ให้ clone ไปวางใน preview ให้ตรวจต่อ
	if stats.particles == 0 and stats.beams == 0 and stats.trails == 0 and stats.lights == 0 then
		local okClone, clone = pcall(function() return src:Clone() end)
		if okClone and clone then
			if clone:IsA("Model") or clone:IsA("Folder") then
				local okT, res = pcall(function()
					local parts = 0
					for _, dd in ipairs(clone:GetDescendants()) do
						if dd:IsA("BasePart") then parts += 1 end
					end
					if offset and clone:IsA("Model") then
						clone:PivotTo(CFrame.new(delta.Position) * clone:GetPivot())
					elseif offset then
						for _, dd in ipairs(clone:GetDescendants()) do
							if dd:IsA("BasePart") then dd.CFrame = delta * dd.CFrame end
						end
					end
					return parts
				end)
				clone.Parent = model
				stats.cloned = okT and res or 1
			elseif clone:IsA("BasePart") then
				clone.CFrame = delta * clone.CFrame
				clone.Parent = model
				stats.cloned = 1
				firstPart = clone
			else
				clone.Parent = model
				stats.cloned = 1
			end
		end
		if stats.cloned == 0 then
			model:Destroy()
			return "ERROR: ไม่พบ ParticleEmitter/Beam/Trail/Light/Fire/Smoke ใน " .. a.path .. " และ clone ไม่สำเร็จ"
		end
	end

	model.Parent = root
	if firstPart then model.PrimaryPart = firstPart end

	local pathOut = "Workspace." .. PREVIEW_FOLDER_NAME .. "." .. pname
	local msg
	if stats.cloned > 0 and stats.particles == 0 and stats.beams == 0 and stats.trails == 0 and stats.lights == 0 then
		msg = string.format("preview_vfx %s: ไม่พบ emitter จึง clone ของเดิม (%d parts) ไปวางที่ %s (ตรวจด้วย focus_camera + take_screenshot)", pname, stats.cloned, pathOut)
	else
		msg = string.format("preview_vfx %s at t=%.2fs: particles=%d beams=%d trails=%d lights=%d parts=%d -> %s. ตรวจต่อ: focus_camera(path=\"%s\") แล้ว take_screenshot",
			pname, t, stats.particles, stats.beams, stats.trails, stats.lights, stats.total, pathOut, pathOut)
		if stats.capped then msg ..= " (part cap " .. MAX_PREVIEW_PARTS .. " reached)" end
		if stats.particles == 0 and stats.beams == 0 and stats.trails == 0 and stats.lights == 0 then
			msg ..= " (ไม่มีอนุภาคมีชีวิตที่เวลานี้ ลอง time น้อยลง)"
		end
	end
	return msg
end

local function buildMannequin(rig, color)
	local function mkPart(name, size, transparency, meshType)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Anchored = true
		p.CanCollide = false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = color
		p.Transparency = transparency or 0
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if meshType then
			local m = Instance.new("SpecialMesh")
			m.MeshType = meshType
			m.Parent = p
		end
		p.Parent = rig
		return p
	end
	local hrp = mkPart("HumanoidRootPart", Vector3.new(2, 2, 1), 1, nil)
	local torso = mkPart("Torso", Vector3.new(2, 2, 1), 0, nil)
	local head = mkPart("Head", Vector3.new(2, 1, 1), 0, Enum.MeshType.Head)
	local la = mkPart("Left Arm", Vector3.new(1, 2, 1), 0, nil)
	local ra = mkPart("Right Arm", Vector3.new(1, 2, 1), 0, nil)
	local ll = mkPart("Left Leg", Vector3.new(1, 2, 1), 0, nil)
	local rl = mkPart("Right Leg", Vector3.new(1, 2, 1), 0, nil)
	local hum = Instance.new("Humanoid")
	pcall(function() hum.RigType = Enum.HumanoidRigType.R6 end)
	hum.Parent = rig

	local central = CFrame.Angles(math.pi / 2, -math.pi, 0)
	local leftRot = CFrame.Angles(0, -math.pi / 2, 0)
	local rightRot = CFrame.Angles(0, math.pi / 2, 0)
	local joints = {
		{ name = "RootJoint", p0 = hrp, p1 = torso, c0 = central, c1 = central },
		{ name = "Neck", p0 = torso, p1 = head, c0 = CFrame.new(0, 1, 0) * central, c1 = CFrame.new(0, -0.5, 0) * central },
		{ name = "Left Shoulder", p0 = torso, p1 = la, c0 = CFrame.new(-1, 0.5, 0) * leftRot, c1 = CFrame.new(0.5, 0.5, 0) * leftRot },
		{ name = "Right Shoulder", p0 = torso, p1 = ra, c0 = CFrame.new(1, 0.5, 0) * rightRot, c1 = CFrame.new(-0.5, 0.5, 0) * rightRot },
		{ name = "Left Hip", p0 = torso, p1 = ll, c0 = CFrame.new(-1, -1, 0) * leftRot, c1 = CFrame.new(-0.5, 1, 0) * leftRot },
		{ name = "Right Hip", p0 = torso, p1 = rl, c0 = CFrame.new(1, -1, 0) * rightRot, c1 = CFrame.new(0.5, 1, 0) * rightRot },
	}
	for _, j in ipairs(joints) do
		local m = Instance.new("Motor6D")
		m.Name = j.name
		m.Part0 = j.p0
		m.Part1 = j.p1
		m.C0 = j.c0
		m.C1 = j.c1
		m.Parent = j.p0
	end
	rig.PrimaryPart = hrp
	return hrp
end

local function collectPoseMapFromKeyframe(kf)
	local map = {}
	for _, d in ipairs(kf:GetDescendants()) do
		if d:IsA("Pose") then
			map[d.Name] = d.CFrame
		end
	end
	return map
end

local function sampleKeyframeSequence(seq, tt, wrap)
	local kfs = {}
	for _, c in ipairs(seq:GetChildren()) do
		if c:IsA("Keyframe") then table.insert(kfs, c) end
	end
	table.sort(kfs, function(x, y) return x.Time < y.Time end)
	if #kfs == 0 then return {}, 0, 0 end
	local maxT = kfs[#kfs].Time
	if wrap and maxT > 0 and tt > maxT then tt = tt % maxT end
	if tt < 0 then tt = 0 end
	if tt > maxT then tt = maxT end
	local k0, k1 = kfs[1], kfs[#kfs]
	for i = 1, #kfs - 1 do
		if tt >= kfs[i].Time and tt <= kfs[i + 1].Time then
			k0, k1 = kfs[i], kfs[i + 1]
			break
		end
	end
	local alpha = 0
	if k1.Time > k0.Time then alpha = math.clamp((tt - k0.Time) / (k1.Time - k0.Time), 0, 1) end
	if k0 == k1 then alpha = 0 end
	local map0 = collectPoseMapFromKeyframe(k0)
	local map1 = (k1 == k0) and map0 or collectPoseMapFromKeyframe(k1)
	local out = {}
	local names = {}
	for name in pairs(map0) do names[name] = true end
	for name in pairs(map1) do names[name] = true end
	for name in pairs(names) do
		local a = map0[name] or CFrame.new()
		local b = map1[name] or CFrame.new()
		if alpha <= 0 then out[name] = a
		elseif alpha >= 1 then out[name] = b
		else out[name] = a:Lerp(b, alpha) end
	end
	return out, tt, maxT
end

local function previewAnimation(a)
	local seq
	if a.animation and a.animation ~= "" then
		local s = find(a.animation)
		if s:IsA("KeyframeSequence") then seq = s end
	elseif a.path and a.path ~= "" then
		local s = find(a.path)
		if s:IsA("KeyframeSequence") then seq = s end
	end
	if a.animation and not seq then return "ERROR: animation ไม่ใช่ KeyframeSequence: " .. tostring(a.animation) end

	local poseMap = {}
	local askedTime = tonumber(a.time) or 0
	local shownTime, duration = 0, 0
	if seq then
		poseMap, shownTime, duration = sampleKeyframeSequence(seq, askedTime, a.wrap == true)
	elseif type(a.poses) == "table" and #a.poses > 0 then
		for _, pd in ipairs(a.poses) do
			if pd.part then
				local pos = vec3(pd.pos, Vector3.zero)
				local rot = vec3(pd.rot, Vector3.zero)
				poseMap[pd.part] = CFrame.new(pos) * CFrame.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z))
			end
		end
		shownTime = askedTime
	else
		return "ERROR: ต้องระบุ animation (path ของ KeyframeSequence) หรือ poses"
	end

	local root = previewFolder()
	local pname = a.name or ("Pose_" .. (seq and seq.Name or "Rig"))
	local model = newPreviewModel(root, pname, "POSE", a.animation or a.path or "inline", shownTime)

	local rig
	if a.source and a.source ~= "" then
		local srcRig = find(a.source)
		if not srcRig:IsA("Model") then
			model:Destroy()
			return "ERROR: source ต้องเป็น Model (rig ที่มี Humanoid + Motor6D)"
		end
		local okClone, clone = pcall(function() return srcRig:Clone() end)
		if not okClone or not clone then
			model:Destroy()
			return "ERROR: clone source rig ไม่สำเร็จ"
		end
		rig = clone
		rig.Parent = model
	else
		local col = Color3.fromRGB(163, 162, 165)
		if a.color then
			col = Color3.fromRGB(a.color.r or 163, a.color.g or 162, a.color.b or 165)
		end
		rig = Instance.new("Model")
		rig.Name = "MCPPoseRig"
		rig.Parent = model
		buildMannequin(rig, col)
	end

	-- แช่ทุกชิ้นให้แข็งเพื่อไม่ให้ physics ขยับหุ่นในโหมด Edit
	local allParts = {}
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			table.insert(allParts, d)
		end
	end
	if #allParts == 0 then
		model:Destroy()
		return "ERROR: rig ไม่มี BasePart"
	end

	local motors, childrenOf, isChild = {}, {}, {}
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 then
			table.insert(motors, d)
			childrenOf[d.Part0] = childrenOf[d.Part0] or {}
			table.insert(childrenOf[d.Part0], d)
			isChild[d.Part1] = true
		end
	end

	local rootPart = rig.PrimaryPart
	if not rootPart or isChild[rootPart] then
		rootPart = nil
		for _, p in ipairs(allParts) do
			if not isChild[p] then
				rootPart = p
				break
			end
		end
	end
	if not rootPart then rootPart = allParts[1] end

	local gx, gy, gz = 0, 0, 0
	if a.position then
		gx, gy, gz = a.position.x or 0, a.position.y or 0, a.position.z or 0
	elseif a.x or a.y or a.z then
		gx, gy, gz = a.x or 0, a.y or 0, a.z or 0
	end
	local baseCF = CFrame.new(gx, gy + 3, gz) * CFrame.Angles(0, math.rad(tonumber(a.facing) or 0), 0)

	local poseFor = function(motor)
		local cf = poseMap[motor.Part1.Name]
		if cf then return cf end
		cf = poseMap[motor.Name]
		if cf then return cf end
		return nil
	end

	rootPart.CFrame = baseCF
	local visited = {}
	local applied = {}
	local appliedSet = {}
	local function applyFrom(part)
		if visited[part] then return end
		visited[part] = true
		for _, m in ipairs(childrenOf[part] or {}) do
			local pcf = poseFor(m)
			if pcf then
				pcall(function() m.Transform = pcf end)
				if not appliedSet[m.Part1.Name] then
					appliedSet[m.Part1.Name] = true
					table.insert(applied, m.Part1.Name)
				end
			else
				pcf = CFrame.new()
			end
			m.Part1.CFrame = part.CFrame * m.C0 * pcf * m.C1:Inverse()
			applyFrom(m.Part1)
		end
	end
	applyFrom(rootPart)

	-- ถ้ามี motor ที่หลุดกราฟ (Part0 ไม่ใช่ชิ้นใน rig) ให้วางตาม baseCF
	for _, m in ipairs(motors) do
		if not visited[m.Part1] then
			local pcf = poseFor(m) or CFrame.new()
			m.Part1.CFrame = baseCF * m.C0 * pcf * m.C1:Inverse()
			visited[m.Part1] = true
		end
	end

	model.Parent = root
	model.PrimaryPart = rootPart

	local pathOut = "Workspace." .. PREVIEW_FOLDER_NAME .. "." .. pname
	local poseText = #applied > 0 and table.concat(applied, ", ") or "rest pose"
	local durText = seq and string.format("%.2fs/%.2fs", shownTime, duration) or string.format("%.2fs", shownTime)
	return string.format("preview_animation %s at %s: posed %d joint(s) [%s], rig %d parts -> %s. ตรวจต่อ: focus_camera(path=\"%s\") แล้ว take_screenshot (ลอง time อื่นเพื่อดูท่าอื่น)",
		pname, durText, #applied, poseText, #allParts, pathOut, pathOut)
end

local function clearPreviews(a)
	local root = workspace:FindFirstChild(PREVIEW_FOLDER_NAME)
	if not root then return "no previews (ไม่พบ Workspace._MCPPreview)" end
	local removed = 0
	local function tryDestroy(obj)
		if obj and obj ~= root and obj:IsDescendantOf(root) then
			obj:Destroy()
			removed += 1
		end
	end
	if a.path and a.path ~= "" then
		local ok, obj = pcall(find, a.path)
		if ok then tryDestroy(obj) end
	elseif a.name and a.name ~= "" and a.name ~= "*" then
		local obj = root:FindFirstChild(a.name) or root:FindFirstChild(a.name, true)
		tryDestroy(obj)
	elseif a.kind and a.kind ~= "" and a.kind ~= "all" then
		local kind = string.upper(a.kind)
		for _, c in ipairs(root:GetChildren()) do
			if c.Name ~= a.name and string.upper(tostring(c:GetAttribute("MCPPreview") or "")) == kind then
				c:Destroy()
				removed += 1
			end
		end
	else
		for _, c in ipairs(root:GetChildren()) do
			c:Destroy()
			removed += 1
		end
	end
	if #root:GetChildren() == 0 then root:Destroy() end
	return "cleared " .. removed .. " preview(s)"
end

local function run(tool, a)
	a = a or {}
	local changes = tool == "run_luau" or tool == "create_script"
		or tool == "create_model" or tool == "create_animation"
		or tool == "create_instance" or tool == "set_lighting"
		or (tool == "create_part" and lastTool ~= "create_part")
	if changes then backup() end
	lastTool = tool

	if tool == "undo" then
		return undo()
	elseif tool == "run_luau" then
		return runLuau(a.code)
	elseif tool == "create_model" then
		return createModel(a)
	elseif tool == "create_animation" then
		return createAnimation(a)
	elseif tool == "list_map" then
		local lines = {}
		local children = find(a.path or "Workspace"):GetChildren()
		for i, child in children do
			if i > 200 then
				table.insert(lines, "... and " .. (#children - 200) .. " more")
				break
			end
			table.insert(lines, describe(child))
		end
		return #lines > 0 and table.concat(lines, "\n") or "empty"
	elseif tool == "read_script" then
		return find(a.path).Source
	elseif tool == "create_part" then
		local parent = workspace
		if a.folder then
			parent = workspace:FindFirstChild(a.folder)
			if not parent then
				parent = Instance.new("Folder")
				parent.Name = a.folder
				parent.Parent = workspace
			end
		end
		local p = Instance.new("Part")
		p.Name, p.Anchored = a.name, true
		p.Shape = Enum.PartType[a.shape or "Block"]
		p.Size = Vector3.new(a.sx, a.sy, a.sz)
		p.Position = Vector3.new(a.x, a.y, a.z)
		if a.shape == "Cylinder" then
			p.Size = Vector3.new(a.sy, a.sx, a.sz)
			p.Orientation = Vector3.new(0, 0, 90)
		end
		p.Color = Color3.fromRGB(a.r or 160, a.g or 160, a.b or 160)
		p.Parent = parent
		return "created " .. a.name
	elseif tool == "create_script" then
		local s = Instance.new("Script")
		s.Name, s.Source = a.name, a.source
		s.Parent = game:GetService("ServerScriptService")
		return "created script " .. a.name

	-- เครื่องมือ Diagnostic & Roblox Studio
	elseif tool == "get_logs" then
		local limit = a.limit or 50
		local startIdx = math.max(1, #recentLogs - limit + 1)
		local out = {}
		for i = startIdx, #recentLogs do
			table.insert(out, recentLogs[i])
		end
		if a.clear then
			recentLogs = {}
		end
		return #out > 0 and table.concat(out, "\n") or "(no logs)"

	elseif tool == "get_selection" then
		local sel = Selection:Get()
		if #sel == 0 then return "(nothing selected)" end
		local out = {}
		for _, obj in ipairs(sel) do
			table.insert(out, obj:GetFullName() .. " [" .. obj.ClassName .. "]")
		end
		return table.concat(out, "\n")

	elseif tool == "select_objects" then
		local targets = {}
		for _, p in ipairs(a.paths or {}) do
			local ok, obj = pcall(find, p)
			if ok and obj then
				table.insert(targets, obj)
			end
		end
		Selection:Set(targets)
		return "Selected " .. #targets .. " object(s)"

	elseif tool == "focus_camera" then
		local cam = workspace.CurrentCamera
		if not cam then return "ERROR: No CurrentCamera" end
		local targetPos, radius
		if a.path and a.path ~= "" then
			local obj = find(a.path)
			if obj:IsA("BasePart") then
				targetPos = obj.Position
				radius = obj.Size.Magnitude * 0.5
			else
				local okBB, bbCF, bbSize = pcall(function() return obj:GetBoundingBox() end)
				if okBB and bbCF and bbSize then
					targetPos = bbCF.Position
					radius = bbSize.Magnitude * 0.5
				else
					return "ERROR: Object has no 3D position"
				end
			end
		elseif a.x and a.y and a.z then
			targetPos = Vector3.new(a.x, a.y, a.z)
		else
			return "ERROR: Provide path or x, y, z"
		end
		local dist = tonumber(a.distance) or (radius and math.clamp(radius * 1.8 + 4, 6, 200) or 20)
		local yaw = math.rad(tonumber(a.yaw) or 45)
		local elev = math.rad(tonumber(a.elevation) or 27)
		local dir = Vector3.new(math.cos(elev) * math.sin(yaw), math.sin(elev), math.cos(elev) * math.cos(yaw))
		local camPos = targetPos + dir * dist
		cam.CFrame = CFrame.lookAt(camPos, targetPos)
		if a.fov then cam.FieldOfView = math.clamp(tonumber(a.fov) or 70, 20, 100) end
		return string.format("Camera focused on (%.1f, %.1f, %.1f) dist=%.1f yaw=%d elev=%d", targetPos.X, targetPos.Y, targetPos.Z, dist, tonumber(a.yaw) or 45, tonumber(a.elevation) or 27)

	elseif tool == "create_instance" then
		local parent = find(a.parent or "Workspace")
		local inst = Instance.new(a.class_name)
		inst.Name = a.name
		inst.Parent = parent
		return "Created " .. inst:GetFullName() .. " [" .. inst.ClassName .. "]"

	elseif tool == "set_lighting" then
		if a.clock_time ~= nil then Lighting.ClockTime = a.clock_time end
		if a.brightness ~= nil then Lighting.Brightness = a.brightness end
		if a.fog_end ~= nil then Lighting.FogEnd = a.fog_end end
		if a.ambient_r ~= nil and a.ambient_g ~= nil and a.ambient_b ~= nil then
			Lighting.Ambient = Color3.fromRGB(a.ambient_r, a.ambient_g, a.ambient_b)
		end
		return string.format("Lighting updated (ClockTime=%.1f, Brightness=%.1f)", Lighting.ClockTime, Lighting.Brightness)

	elseif tool == "raycast_view" then
		local cam = workspace.CurrentCamera
		if not cam then return "ERROR: No CurrentCamera" end
		local dist = a.distance or 200
		local result = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * dist)
		if not result then return "Nothing hit within " .. dist .. " studs" end
		return string.format("Hit: %s [%s] at distance %.1f studs, pos (%.1f, %.1f, %.1f)",
			result.Instance:GetFullName(), result.Instance.ClassName, result.Distance,
			result.Position.X, result.Position.Y, result.Position.Z)

	elseif tool == "get_studio_state" then
		local mode = RunService:IsRunning() and (RunService:IsClient() and "Play (Client)" or "Play (Server)") or "Edit"
		local cam = workspace.CurrentCamera
		local camPos = cam and string.format("(%.1f, %.1f, %.1f)", cam.CFrame.Position.X, cam.CFrame.Position.Y, cam.CFrame.Position.Z) or "nil"
		local partCount = 0
		for _, v in ipairs(workspace:GetDescendants()) do
			if v:IsA("BasePart") then partCount += 1 end
		end
		local previewFolder = workspace:FindFirstChild(PREVIEW_FOLDER_NAME)
		local previewCount = previewFolder and #previewFolder:GetChildren() or 0
		local previewNames = {}
		if previewFolder then
			for i, c in ipairs(previewFolder:GetChildren()) do
				if i <= 6 then table.insert(previewNames, c.Name) end
			end
		end
		local namesText = #previewNames > 0 and (" [" .. table.concat(previewNames, ", ") .. "]") or ""
		return string.format("Mode: %s | Workspace Parts: %d | Camera: %s | _MCPPreview items: %d%s | Plugin: %s",
			mode, partCount, camPos, previewCount, namesText, MODE)

	elseif tool == "preview_vfx" then
		return previewVfx(a)
	elseif tool == "preview_animation" then
		return previewAnimation(a)
	elseif tool == "clear_preview" then
		return clearPreviews(a)
	end

	return "ERROR: unknown tool"
end

local function loop()
	while on do
		local ok, res = pcall(Http.RequestAsync, Http, {Url = URL, Headers = {["X-Token"] = TOKEN, ["X-Mode"] = MODE, ["X-Client"] = CLIENT_ID}})
		if ok and res.Success then
			local job = Http:JSONDecode(res.Body)
			if job.id then
				local done, result = pcall(run, job.tool, job.args)
				History:SetWaypoint("MyMCP " .. job.tool)
				pcall(Http.RequestAsync, Http, {
					Url = URL, Method = "POST",
					Headers = {["X-Token"] = TOKEN, ["X-Mode"] = MODE, ["X-Client"] = CLIENT_ID, ["Content-Type"] = "application/json"},
					Body = Http:JSONEncode({id = job.id, result = done and result or ("ERROR: " .. tostring(result))}),
				})
			end
		end
		if not ok then
			warn("MyMCP:", res)
			task.wait(2)
		elseif not res.Success then
			warn("MyMCP:", res.StatusCode)
			task.wait(2)
		end
		task.wait(0.2)
	end
end

button.Click:Connect(function()
	on = not on
	button:SetActive(on)
	print(on and ("MyMCP (" .. MODE .. "): เปิด") or "MyMCP: ปิด")
	if on then task.spawn(loop) end
end)
