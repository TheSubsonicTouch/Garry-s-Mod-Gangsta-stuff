--[[
	BSMod Kick Ground Hit Effect
	Creates a dust puff when kicking/punching surfaces
]]

-- Performance: Cache globals
local math_random = math.random
local math_Rand = math.Rand
local Vector = Vector
local VectorRand = VectorRand
local ParticleEmitter = ParticleEmitter

-- Reusable gravity vector
local GRAVITY = Vector(0, 0, -50)

function EFFECT:Init(data)
	local pos = data:GetOrigin()
	local norm = data:GetNormal()
	local emitter = ParticleEmitter(pos)
	
	if not emitter then return end
	
	-- Create multiple particles for a better dust effect
	for i = 1, 3 do
		local particle = emitter:Add("effects/flour", pos + norm * math_random(2, 5))
		if particle then
			particle:SetDieTime(math_Rand(0.3, 0.6))
			particle:SetStartAlpha(math_random(180, 255))
			particle:SetEndAlpha(0)
			particle:SetStartSize(math_random(3, 6))
			particle:SetEndSize(math_random(8, 14))
			particle:SetColor(30, 30, 30)
			particle:SetCollide(true)
			particle:SetBounce(0.3)
			particle:SetVelocity(norm * math_random(10, 30) + VectorRand() * 5)
			particle:SetGravity(GRAVITY)
			particle:SetRoll(math_Rand(0, 360))
			particle:SetRollDelta(math_Rand(-2, 2))
		end
	end
	
	emitter:Finish()
end

function EFFECT:Think()
	return false
end

function EFFECT:Render()
end
