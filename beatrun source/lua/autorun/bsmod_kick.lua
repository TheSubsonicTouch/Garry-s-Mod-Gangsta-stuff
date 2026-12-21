--[[
BSMod Kick System
Original by LeErOy NeWmAn and WHORSHIPPER
Optimized for BSMod Extended
]]

-- Performance: Cache frequently used globals
local IsValid = IsValid
local CurTime = CurTime
local math_random = math.random
local Vector = Vector
local Angle = Angle
local hook_Add = hook.Add
local timer_Simple = timer.Simple
local timer_Create = timer.Create
local timer_Remove = timer.Remove

if SERVER then
	include("kick_animapi/boneanimlib.lua")
end
if CLIENT then	
	include("kick_animapi/cl_boneanimlib.lua") 
end

-- Register kick animation
RegisterLuaAnimation('bsmod_kickanim', {
	FrameData = {
		{
			BoneInfo = {
				['ValveBiped.Bip01_R_Calf'] = { RU = -44.555652469149 },
				['ValveBiped.Bip01_R_Thigh'] = { RU = -50.441395011994 }
			},
			FrameRate = 4
		},
		{
			BoneInfo = {
				['ValveBiped.Bip01_R_Calf'] = {},
				['ValveBiped.Bip01_R_Thigh'] = {}
			},
			FrameRate = 2
		}
	},
	Type = TYPE_GESTURE
})

local function CalcPlayerModelsAngle(ply)
	local defans = Angle(-90, 0, 0)
	if ply:Health() <= 0 then return defans end
	local StartAngle = ply:EyeAngles()
	if not StartAngle then return defans end
	return Angle((StartAngle.p) / 1.1 - 20, StartAngle.y, 0)
end

if CLIENT then
	util.PrecacheSound("player/kick/foot_fire.wav")
	util.PrecacheSound("player/kick/foot_kickbody.wav")
	util.PrecacheSound("player/kick/foot_kickwall.wav")
	
	local kickvmoffset = Vector(-10, 0, -12.5)
	local kickSequences = {"leg_attack", "leg_attack3", "leg_attack4"}
	
	-- Track kick state locally instead of NWBool polling
	local isKicking = false
	local kickStopTime = 0
	
	-- Cleanup helper
	local function CleanupKickLegs(ply)
		if IsValid(ply.CreateLegs) then
			ply.CreateLegs:Remove()
			ply.CreateLegs = nil
		end
		if IsValid(ply.CreatePMLegs) then
			ply.CreatePMLegs:Remove()
			ply.CreatePMLegs = nil
		end
	end
	
	net.Receive("Kicking", function()
		local ply = LocalPlayer()
		if not IsValid(ply) or not ply:Alive() then return end
		
		isKicking = net.ReadBool()
		
		if isKicking then
			kickStopTime = CurTime() + 0.7
			
			if IsValid(ply.CreateLegs) then
				ply.CreateLegs:SetSequence(ply.CreateLegs:LookupSequence(kickSequences[math_random(1, 3)]))
				ply.CreateLegs:SetCycle(0)
			end
		end
	end)

	-- Only run Think when actually kicking (performance optimization)
	hook_Add("Think", "BSModKickThink", function()
		local ply = LocalPlayer()
		if not IsValid(ply) then return end
		
		-- Quick exit if not kicking and no cleanup needed
		local currentTime = CurTime()
		local shouldBeKicking = isKicking and kickStopTime > currentTime
		
		-- Don't show kick legs during killmoves
		if ply.inKillMove then
			CleanupKickLegs(ply)
			isKicking = false
			return
		end
		
		local isFirstPerson = GetViewEntity() == ply and (not ply.ShouldDrawLocalPlayer or not ply:ShouldDrawLocalPlayer())
		
		if isFirstPerson and shouldBeKicking then
			local off = Vector(kickvmoffset.x, kickvmoffset.y, kickvmoffset.z)
			local modelAngle = CalcPlayerModelsAngle(ply)
			off:Rotate(modelAngle)
			local shootPos = ply:GetShootPos()
			local targetPos = shootPos + off
			
			-- Create or update leg animation model
			if not IsValid(ply.CreateLegs) then
				ply.CreateLegs = ClientsideModel("models/weapons/c_limbs.mdl", RENDERGROUP_TRANSLUCENT)
				ply.CreateLegs:Spawn()
				ply.CreateLegs:SetPos(targetPos)
				ply.CreateLegs:SetAngles(modelAngle)
				ply.CreateLegs:SetParent(ply)
				ply.CreateLegs:SetNoDraw(true)
				ply.CreateLegs:SetCycle(0)
				ply.CreateLegs:SetSequence(ply.CreateLegs:LookupSequence(kickSequences[math_random(1, 3)]))
				ply.CreateLegs:SetPlaybackRate(1)
				ply.CreateLegs.LastTick = currentTime
			else
				local dt = currentTime - (ply.CreateLegs.LastTick or currentTime)
				ply.CreateLegs:SetPos(targetPos)
				ply.CreateLegs:SetAngles(modelAngle)
				ply.CreateLegs:FrameAdvance(dt)
				ply.CreateLegs.LastTick = currentTime
			end
			
			-- Create or update playermodel legs
			if not IsValid(ply.CreatePMLegs) then
				ply.CreatePMLegs = ClientsideModel(ply:GetModel(), RENDERGROUP_TRANSLUCENT)
				ply.CreatePMLegs:Spawn()
				ply.CreatePMLegs:SetParent(ply.CreateLegs)
				ply.CreatePMLegs:SetPos(targetPos)
				ply.CreatePMLegs:SetAngles(modelAngle)
				ply.CreatePMLegs:SetSkin(ply:GetSkin())
				ply.CreatePMLegs:SetColor(ply:GetColor())
				ply.CreatePMLegs:SetMaterial(ply:GetMaterial())
				ply.CreatePMLegs:SetRenderMode(ply:GetRenderMode())
				
				for _, bodygroup in ipairs(ply:GetBodyGroups()) do
					ply.CreatePMLegs:SetBodygroup(bodygroup.id, ply:GetBodygroup(bodygroup.id))
				end
				
				ply.CreatePMLegs:DrawShadow(false)
				local playerColor = ply:GetPlayerColor()
				ply.CreatePMLegs.GetPlayerColor = function() 
					return Vector(playerColor.r, playerColor.g, playerColor.b) 
				end
				ply.CreatePMLegs:SetNoDraw(false)
				ply.CreatePMLegs:AddEffects(EF_BONEMERGE)
				ply.CreatePMLegs:SetPlaybackRate(1)
				ply.CreatePMLegs.LastTick = currentTime
			else
				local dt = currentTime - (ply.CreatePMLegs.LastTick or currentTime)
				ply.CreatePMLegs:SetPos(targetPos)
				ply.CreatePMLegs:SetAngles(modelAngle)
				ply.CreatePMLegs:FrameAdvance(dt)
				ply.CreatePMLegs:DrawModel()
				ply.CreatePMLegs.LastTick = currentTime
			end
		elseif IsValid(ply.CreateLegs) or IsValid(ply.CreatePMLegs) then
			-- Only cleanup if models exist
			CleanupKickLegs(ply)
		end
	end)
	
	-- Cleanup on death/spawn
	hook_Add("PlayerDeath", "BSModKickCleanup", function(ply)
		if ply == LocalPlayer() then
			CleanupKickLegs(ply)
			isKicking = false
		end
	end)
end


-- Server-side kick logic
if SERVER then
	util.AddNetworkString("Kicking")
	
	-- Cache ConVars
	local cv_kick_enabled, cv_kick_delay, cv_kick_damage_min, cv_kick_damage_max
	local cv_kick_viewpunch, cv_kick_blowdoor, cv_kick_chancetoblowdoor, cv_killmove_by_kicking
	
	local function CacheKickConVars()
		cv_kick_enabled = GetConVar("bsmod_kick_enabled")
		cv_kick_delay = GetConVar("bsmod_kick_delay")
		cv_kick_damage_min = GetConVar("bsmod_kick_damage_min")
		cv_kick_damage_max = GetConVar("bsmod_kick_damage_max")
		cv_kick_viewpunch = GetConVar("bsmod_kick_viewpunch_amount")
		cv_kick_blowdoor = GetConVar("bsmod_kick_blowdoor")
		cv_kick_chancetoblowdoor = GetConVar("bsmod_kick_chancetoblowdoor")
		cv_killmove_by_kicking = GetConVar("bsmod_killmove_by_kicking")
	end
	
	hook_Add("Initialize", "BSModCacheKickConVars", CacheKickConVars)
	timer_Simple(0, function() if not cv_kick_enabled then CacheKickConVars() end end)
	
	local function GetCVarInt(cv)
		return cv and cv:GetInt() or 0
	end
	local function GetCVarFloat(cv)
		return cv and cv:GetFloat() or 0
	end
	
	-- Kick a door off its hinges
	local function FakeDoor(Door, attacker, amount)
		local pos = Door:GetPos()
		local ang = Door:GetAngles()
		local model = Door:GetModel()
		local skin = Door:GetSkin()

		Door:SetNotSolid(true)
		Door:SetNoDraw(true)

		local ent = ents.Create("prop_physics")
		ent:SetPos(pos)
		ent:SetAngles(ang)
		ent:SetModel(model)
		if skin then ent:SetSkin(skin) end
		ent:Spawn()
		ent:EmitSound("physics/wood/wood_furniture_break" .. math_random(1, 2) .. ".wav", 100)
		
		local force = attacker:GetAimVector() * (amount * 300)
		ent:SetVelocity(force)
		
		local phys = ent:GetPhysicsObject()
		if IsValid(phys) then
			phys:ApplyForceCenter(force)
		end
		
		-- Reset door after delay
		timer_Simple(10, function()
			if IsValid(Door) then
				Door:SetNotSolid(false)
				Door:SetNoDraw(false)
			end
			SafeRemoveEntity(ent)
		end)
	end
	
	-- Reusable trace structure
	local kickTraceData = {}
	
	local function KickHit(ply)
		if not IsValid(ply) or ply.inKillMove then return end
		
		local damageMin = GetCVarInt(cv_kick_damage_min)
		local damageMax = GetCVarInt(cv_kick_damage_max)
		if damageMin > damageMax then damageMin = damageMax end
		local damage = math_random(damageMin, damageMax)
		
		local shootPos = ply:GetShootPos()
		local eyeDir = ply:EyeAngles():Forward()
		
		local bul = {
			Attacker = ply,
			Damage = damage,
			Force = 25,
			Distance = 75,
			HullSize = 2,
			Tracer = 0,
			Dir = eyeDir,
			Src = shootPos,
			Callback = function(attacker, trace, damageinfo)
				if not trace or not trace.Hit then return end
				
				local hitDist = trace.HitPos:DistToSqr(shootPos)
				if hitDist > 5625 then return end -- 75^2
				
				util.ScreenShake(trace.HitPos, 1.5, 12, 0.4, 200)
				
				local hitEnt = trace.Entity
				
				if trace.MatType == MAT_FLESH and IsValid(hitEnt) then
					hitEnt:EmitSound("player/kick/foot_kickbody.wav", 100)
					
					-- Push NPCs/players back
					if hitEnt:IsNPC() or hitEnt:IsPlayer() or hitEnt:IsNextBot() then
						local pushDir = eyeDir * 300
						pushDir.z = 100 -- Slight upward push
						hitEnt:SetVelocity(pushDir)
					end
				else
					ply:EmitSound("player/kick/foot_kickwall.wav", 100)
					
					local fx = EffectData()
					fx:SetOrigin(trace.HitPos)
					fx:SetNormal(trace.HitNormal)
					util.Effect("kick_groundhit", fx)
				end
				
				-- Door kicking
				if IsValid(hitEnt) then
					local entClass = hitEnt:GetClass()
					if entClass == "func_door_rotating" or entClass == "prop_door_rotating" then
						local canBlowDoor = GetCVarInt(cv_kick_blowdoor) >= 1
						local blowChance = GetCVarInt(cv_kick_chancetoblowdoor)
						
						if canBlowDoor and math_random(1, blowChance) == 1 and entClass == "prop_door_rotating" then
							FakeDoor(hitEnt, ply, damage)
						else
							ply:EmitSound("ambient/materials/door_hit1.wav", 100)
							
							local oldname = ply:GetName()
							local tempName = "kickpl" .. ply:EntIndex()
							ply:SetName(tempName)
							
							hitEnt:SetKeyValue("Speed", "500")
							hitEnt:SetKeyValue("Open Direction", "Both directions")
							hitEnt:Fire("unlock", "", 0.01)
							hitEnt:Fire("openawayfrom", tempName, 0.01)
							
							timer_Simple(0.02, function()
								if IsValid(ply) then ply:SetName(oldname) end
							end)
							
							timer_Simple(0.3, function()
								if IsValid(hitEnt) then
									hitEnt:SetKeyValue("Speed", "100")
								end
							end)
						end
					end
				end
			end
		}
		
		ply:FireBullets(bul, false)
	end
	
	function BSModKick(ply)
		if not IsValid(ply) then return false end
		
		-- Check if kicking should trigger killmove
		if GetCVarInt(cv_killmove_by_kicking) ~= 0 then
			if KMCheck and KMCheck(ply) then return false end
		end
		
		if not ply:Alive() or ply.inKillMove then return false end
		if GetCVarInt(cv_kick_enabled) ~= 1 then return false end
		
		local currentTime = CurTime()
		local kickDelay = GetCVarFloat(cv_kick_delay)
		if kickDelay <= 0 then kickDelay = 0.7 end
		
		-- Cooldown check
		if ply.bsmod_kick_cooldown and ply.bsmod_kick_cooldown > currentTime then
			return false
		end
		
		ply.bsmod_kick_cooldown = currentTime + kickDelay
		
		local viewPunchAmount = GetCVarFloat(cv_kick_viewpunch)
		
		if ply.ResetLuaAnimation then
			ply:ResetLuaAnimation("bsmod_kickanim")
		end
		
		-- Send kick state to client (lightweight - just a bool)
		net.Start("Kicking")
		net.WriteBool(true)
		net.Send(ply)
		
		ply:ViewPunch(Angle(viewPunchAmount, 0, 0))
		ply:EmitSound("player/kick/foot_fire.wav", 100)
		
		-- Use EntIndex for timer name (more reliable than SteamID)
		local timerName = "BSModKick_" .. ply:EntIndex()
		timer_Remove(timerName)
		timer_Create(timerName, 0.15, 1, function()
			KickHit(ply)
		end)
		
		return true
	end
	
	concommand.Add("bsmod_kick", BSModKick)
	
	-- Reset kick state on spawn
	hook_Add("PlayerSpawn", "BSModKickPlayerSpawn", function(ply)
		ply.bsmod_kick_cooldown = nil
	end)
	
	-- Clean up timers on death
	hook_Add("PlayerDeath", "BSModKickPlayerDeath", function(ply)
		ply.bsmod_kick_cooldown = nil
		timer_Remove("BSModKick_" .. ply:EntIndex())
	end)
	
	-- Clean up timers on disconnect
	hook_Add("PlayerDisconnected", "BSModKickPlayerDisconnected", function(ply)
		timer_Remove("BSModKick_" .. ply:EntIndex())
	end)
end
