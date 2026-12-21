--[[
BSMod Punch SWEP
Original by AnOldLady, ported by RandomPerson189
Optimized for BSMod Extended
]]

-- Performance: Cache globals
local IsValid = IsValid
local CurTime = CurTime
local math_random = math.random
local math_ceil = math.ceil
local Vector = Vector
local Angle = Angle
local bit_band = bit.band

-- Resource files
if SERVER then
	resource.AddFile("models/weapons/c_limbs.mdl")
	resource.AddFile("materials/effects/flour.vmt")
	
	-- Fist sounds
	resource.AddFile("sound/player/fists/fists_crackl.wav")
	resource.AddFile("sound/player/fists/fists_crackr.wav")
	resource.AddFile("sound/player/fists/fists_fire01.wav")
	resource.AddFile("sound/player/fists/fists_fire02.wav")
	resource.AddFile("sound/player/fists/fists_fire03.wav")
	resource.AddFile("sound/player/fists/fists_hit01.wav")
	resource.AddFile("sound/player/fists/fists_hit02.wav")
	resource.AddFile("sound/player/fists/fists_hit03.wav")
	resource.AddFile("sound/player/fists/fists_miss01.wav")
	resource.AddFile("sound/player/fists/fists_miss02.wav")
	resource.AddFile("sound/player/fists/fists_miss03.wav")
	
	-- Kick sounds
	resource.AddFile("sound/player/kick/foot_fire.wav")
	resource.AddFile("sound/player/kick/foot_kickbody.wav")
	resource.AddFile("sound/player/kick/foot_kickdoor.wav")
	resource.AddFile("sound/player/kick/foot_kickguy.wav")
	resource.AddFile("sound/player/kick/foot_kickhead.wav")
	resource.AddFile("sound/player/kick/foot_kickwall.wav")
	
	util.AddNetworkString("bsmodscreenshake")
end

-- Weapon info (shared between client and server)
SWEP.PrintName = "BSMod Punch"
SWEP.Author = "Original by AnOldLady, ported by RandomPerson189"
SWEP.Contact = ""
SWEP.Purpose = "Beat em up!"
SWEP.Instructions = "Left Click: Left punch, Right Click: Right punch, R: Block"
SWEP.Category = "BSMod"
SWEP.Spawnable = true

if CLIENT then
	SWEP.Slot = 0
	SWEP.SlotPos = 1
	SWEP.WepSelectIcon = surface.GetTextureID("vgui/entities/weapon_bsmod_punch")
end

SWEP.ViewModel = "models/weapons/c_limbs.mdl"
SWEP.WorldModel = ""
SWEP.UseHands = true
SWEP.ViewModelFOV = 54

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "none"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.DrawAmmo = false
SWEP.HitDistance = 75

-- Cache sound tables
local FireSounds = {
	"player/fists/fists_fire01.wav",
	"player/fists/fists_fire02.wav",
	"player/fists/fists_fire03.wav"
}

local HitSounds = {
	"player/fists/fists_hit01.wav",
	"player/fists/fists_hit02.wav",
	"player/fists/fists_hit03.wav"
}

local MissSounds = {
	"player/fists/fists_miss01.wav",
	"player/fists/fists_miss02.wav",
	"player/fists/fists_miss03.wav"
}

function SWEP:FireSound()
	self:EmitSound(FireSounds[math_random(1, 3)], 100, 100, 1, CHAN_AUTO)
end

function SWEP:HitSound()
	self:EmitSound(HitSounds[math_random(1, 3)], 100, 100, 1, CHAN_AUTO)
end

function SWEP:MissSound()
	self:EmitSound(MissSounds[math_random(1, 3)], 100, 100, 1, CHAN_AUTO)
end

function SWEP:Initialize()
	-- Precache sounds
	for _, snd in ipairs(FireSounds) do util.PrecacheSound(snd) end
	for _, snd in ipairs(HitSounds) do util.PrecacheSound(snd) end
	for _, snd in ipairs(MissSounds) do util.PrecacheSound(snd) end
	util.PrecacheSound("player/fists/fists_crackl.wav")
	util.PrecacheSound("player/fists/fists_crackr.wav")
	
	self:SetHoldType("fist")
end

function SWEP:SetupDataTables()
	self:NetworkVar("Float", 0, "NextMeleeAttack")
	self:NetworkVar("Float", 1, "NextMeleeAttack2")
end

function SWEP:Deploy()
	if SERVER then
		local owner = self:GetOwner()
		if IsValid(owner) then
			owner.blocking = false
		end
		
		timer.Simple(0.1, function()
			if not IsValid(self) then return end
			self:EmitSound("player/fists/fists_crackl.wav")
		end)
		
		timer.Simple(0.5, function()
			if not IsValid(self) then return end
			self:EmitSound("player/fists/fists_crackr.wav")
		end)
	end
	
	local owner = self:GetOwner()
	if IsValid(owner) then
		local vm = owner:GetViewModel()
		if IsValid(vm) then
			vm:SendViewModelMatchingSequence(vm:LookupSequence("fist_draw"))
		end
	end
	
	return true
end

function SWEP:Reload()
	-- Block is handled in Think
end

function SWEP:Think()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	
	local currentTime = CurTime()
	
	-- Don't process during killmoves
	if owner.inKillMove then
		if owner.blocking then
			owner.blocking = false
			self:SetHoldType("fist")
		end
		return
	end
	
	local vm = owner:GetViewModel()
	
	-- Blocking logic
	if owner:KeyDown(IN_RELOAD) then
		if not owner.blocking then
			if SERVER and IsValid(vm) then
				vm:SendViewModelMatchingSequence(vm:LookupSequence("fist_blocking"))
				if owner.killMovable then owner:SetKillMovable(false) end
			end
			owner.blocking = true
			self:SetHoldType("camera")
		end
	elseif owner.blocking then
		if SERVER and IsValid(vm) then
			vm:SendViewModelMatchingSequence(vm:LookupSequence("fist_blocking_end"))
		end
		owner.blocking = false
		self:SetHoldType("fist")
	end
	
	-- Process melee attacks (combined check for efficiency)
	local meleetime = self:GetNextMeleeAttack()
	local meleetime2 = self:GetNextMeleeAttack2()
	
	if meleetime > 0 and currentTime > meleetime then
		self:DealDamage()
		self:SetNextMeleeAttack(0)
	end
	
	if meleetime2 > 0 and currentTime > meleetime2 then
		self:DealDamage()
		self:SetNextMeleeAttack2(0)
	end
end

-- Cache ConVars (refreshed on access to handle late loading)
local cv_punch_delay, cv_punch_viewpunch, cv_punch_damage_min, cv_punch_damage_max, cv_punch_effect

local function GetPunchConVars()
	if not cv_punch_delay then
		cv_punch_delay = GetConVar("bsmod_punch_delay")
		cv_punch_viewpunch = GetConVar("bsmod_punch_viewpunch_amount")
		cv_punch_damage_min = GetConVar("bsmod_punch_damage_min")
		cv_punch_damage_max = GetConVar("bsmod_punch_damage_max")
		cv_punch_effect = GetConVar("bsmod_punch_effect")
	end
end

function SWEP:PrimaryAttack(right)
	local owner = self:GetOwner()
	if not IsValid(owner) or owner.blocking or owner.inKillMove then return end
	
	GetPunchConVars()
	
	local punchDelay = cv_punch_delay and cv_punch_delay:GetFloat() or 0.4
	local viewPunchAmount = cv_punch_viewpunch and cv_punch_viewpunch:GetFloat() or 2
	
	local vm = owner:GetViewModel()
	local anim = right and "fist_rightpunch" or "fist_leftpunch"
	
	owner:SetAnimation(PLAYER_ATTACK1)
	
	if IsValid(vm) then
		vm:SendViewModelMatchingSequence(vm:LookupSequence(anim))
	end
	
	self:FireSound()
	
	local currentTime = CurTime()
	
	if right then
		owner:ViewPunch(Angle(0, viewPunchAmount, viewPunchAmount))
		self:SetNextSecondaryFire(currentTime + punchDelay)
		self:SetNextMeleeAttack2(currentTime + 0.1)
	else
		owner:ViewPunch(Angle(0, -viewPunchAmount, viewPunchAmount))
		self:SetNextPrimaryFire(currentTime + punchDelay)
		self:SetNextMeleeAttack(currentTime + 0.1)
	end
end

function SWEP:SecondaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) or owner.blocking or owner.inKillMove then return end
	self:PrimaryAttack(true)
end

function SWEP:DealDamage()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	
	owner:LagCompensation(true)
	
	if IsFirstTimePredicted() then
		GetPunchConVars()
		
		local damageMin = cv_punch_damage_min and cv_punch_damage_min:GetInt() or 10
		local damageMax = cv_punch_damage_max and cv_punch_damage_max:GetInt() or 15
		if damageMin > damageMax then damageMin = damageMax end
		local showEffect = cv_punch_effect and cv_punch_effect:GetInt() ~= 0
		
		local shootPos = owner:GetShootPos()
		local eyeDir = owner:EyeAngles():Forward()
		
		local bullet = {
			Num = 1,
			Src = shootPos,
			Dir = eyeDir,
			Spread = Vector(0, 0, 0),
			Tracer = 0,
			Force = 25,
			HullSize = 2,
			Distance = self.HitDistance,
			Damage = math_random(damageMin, damageMax),
			Callback = function(attacker, trace, damageinfo)
				if not trace.Hit then return end
				
				local hitEnt = trace.Entity
				
				if showEffect then
					local fx = EffectData()
					fx:SetOrigin(trace.HitPos)
					fx:SetNormal(trace.HitNormal)
					util.Effect("kick_groundhit", fx)
				end
				
				if IsValid(hitEnt) and (hitEnt:IsNPC() or hitEnt:IsPlayer() or hitEnt:IsNextBot()) then
					-- Push target back
					local pushDir = eyeDir * 280
					pushDir.z = 50 -- Slight upward push
					hitEnt:SetVelocity(pushDir)
					self:HitSound()
				else
					self:MissSound()
				end
				
				util.ScreenShake(trace.HitPos, 0.6, 12, 0.4, 200)
			end
		}
		
		owner:FireBullets(bullet, false)
	end
	
	owner:LagCompensation(false)
end

-- Blocking damage reduction
if SERVER then
	-- Cache blocking resistance ConVar
	local cv_blocking_resistance
	
	-- Environmental damage types that can't be blocked
	local UNBLOCKABLE_DAMAGE = DMG_FALL + DMG_BURN + DMG_DROWN + DMG_POISON + DMG_SLOWBURN + DMG_DROWNRECOVER + DMG_RADIATION
	
	hook.Add("EntityTakeDamage", "BSModPunchTakeDamage", function(ent, dmginfo)
		if not ent.blocking then return end
		if not ent:IsPlayer() then return end -- Only players can block
		
		-- Don't block environmental damage
		local dmgType = dmginfo:GetDamageType()
		if bit_band(dmgType, UNBLOCKABLE_DAMAGE) ~= 0 then
			return
		end
		
		-- Cache ConVar on first use
		if not cv_blocking_resistance then
			cv_blocking_resistance = GetConVar("bsmod_punch_blocking_resistance")
		end
		
		local resistance = cv_blocking_resistance and cv_blocking_resistance:GetInt() or 50
		local damage = dmginfo:GetDamage()
		local reduction = math_ceil((damage / 100) * resistance)
		dmginfo:SetDamage(damage - reduction)
		
		-- Play flinch animation
		local vm = ent:GetViewModel()
		if IsValid(vm) then
			vm:SendViewModelMatchingSequence(vm:LookupSequence("fist_blocking_flinch"))
			
			local duration = vm:SequenceDuration()
			timer.Simple(duration, function()
				if not IsValid(ent) or not ent.blocking then return end
				if not IsValid(vm) then return end
				vm:SendViewModelMatchingSequence(vm:LookupSequence("fist_blocking"))
			end)
		end
	end)
end
