--[[
	BSMod KillMove Model Entity
	Used for killmove animations - handles both player and target models
	Includes automatic cleanup for orphaned entities
]]

AddCSLuaFile()

ENT.Base = "base_anim"
ENT.Type = "anim"
ENT.RenderGroup = RENDERGROUP_BOTH
ENT.AutomaticFrameAdvance = true

-- Performance: Cache globals
local IsValid = IsValid
local CurTime = CurTime
local FrameTime = FrameTime
local Vector = Vector
local Angle = Angle

-- ============================================================================
-- CONSTANTS - Entity lifecycle configuration
-- ============================================================================
local ORPHAN_GRACE_PERIOD = 1  -- Seconds before removing orphaned entities
local MAX_LIFETIME = 30        -- Maximum entity lifetime in seconds (safety timeout)
-- ============================================================================

function ENT:Initialize()
	self.spawnTime = CurTime()
end

function ENT:Think()
	if SERVER then 
		local owner = self:GetOwner()
		local currentTime = CurTime()
		
		-- Remove if owner is invalid or dead
		if not IsValid(owner) then 
			self:Remove() 
			return true
		end
		
		-- Remove if owner is no longer in a killmove (cleanup orphaned entities)
		if not owner.inKillMove and owner.kmModel ~= self and owner.kmAnim ~= self then
			-- Give a small grace period before removing
			if not self.orphanCheckTime then 
				self.orphanCheckTime = currentTime 
			elseif currentTime - self.orphanCheckTime > ORPHAN_GRACE_PERIOD then
				self:Remove()
				return true
			end
		else
			self.orphanCheckTime = nil
		end
		
		-- Safety timeout - remove after MAX_LIFETIME to prevent orphaned entities
		if currentTime - self.spawnTime > MAX_LIFETIME then
			self:Remove()
			return true
		end
		
		-- Handle killmove timing and position sync
		if self.maxKMTime and owner.kmModel == self then
			self.curKMTime = (self.curKMTime or 0) + FrameTime()
			
			-- Near end of killmove, sync player position to animation
			if self.curKMTime > self.maxKMTime - 0.4 then
				local eyesAttachment = self:LookupAttachment("eyes")
				if eyesAttachment and eyesAttachment > 0 then
					local headBone = self:GetAttachment(eyesAttachment)
					if headBone and headBone.Pos then
						local newPos = Vector(headBone.Pos.x, headBone.Pos.y, headBone.Pos.z + (owner:GetPos().z - owner:EyePos().z))
						owner:SetPos(newPos)
						owner:SetEyeAngles(Angle(headBone.Ang.x, headBone.Ang.y, 0))
					end
				end
			end
		end
	end
	
	self:NextThink(CurTime())
	return true
end

-- Remove entity after a delay (used for cleanup after killmove ends)
function ENT:RemoveDelay(delay)
	timer.Simple(delay, function()
		if IsValid(self) then
			self:Remove()
		end
	end)
end

-- Get the weapon attached to this killmove model (for animation purposes)
function ENT:GetActiveWeapon()
	return self.Weapon
end

-- Client-side only below
if SERVER then return end

function ENT:Draw()
	self:DrawModel()
end

function ENT:DrawTranslucent()
	self:Draw()
end
