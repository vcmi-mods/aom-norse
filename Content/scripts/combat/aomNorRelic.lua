-- Battle effects of the Ragnarok pieces. The relic trigger bonuses pass from the hero to the whole army; on each side only the stack with the lowest id runs them. addInfo.mode:
--   alfar     Arrow of the Alfar: when a siege battle starts, own arrow towers deal +val% damage.
--   ornlu     Eye of Ornlu: at the start of the battle enemy level 1-3 stacks get the hidden marker AOM_NOR_RL_ORNLU; own stacks have HATES_TRAIT AOM_NOR_RL_ORNLU (from the artifact) and deal +15% damage to them.
--   ragnarok  Ragnarok (combined): for every own stack wiped out (summons, clones and war machines do not count) the other stacks get +val Attack, cumulative.
local Base = require("battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local function real(server) return not server.describeChanges or server:describeChanges() end
local function add(server, battle, u, b)
	b.valueType = b.valueType or ENUM.BonusValueType.baseNumber
	b.sourceType = b.sourceType or ENUM.BonusSource.other
	b.duration = b.duration or ENUM.BonusDuration.oneBattle
	server:addUnitBonus(battle, u, b, false)
end
local function leader(battle, unit, mode)      -- the living own stack with this mode and the lowest id
	local best = nil
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and not u:isTurret() and u:getSide() == unit:getSide() end)) do
		if best == nil or u:unitID() < best:unitID() then best = u end
	end
	return best ~= nil and best:unitID() == unit:unitID()
end
local DEAD = {}      -- [side] = number of fallen stacks already counted (reset at the start of each battle)

function Script:onBattleStart(server, battle, unit)
	if self.mode == "ragnarok" then DEAD[unit:getSide()] = 0 return end
	if not unit:isAlive() or unit:isTurret() or not leader(battle, unit, self.mode) then return end
	if self.mode == "alfar" then
		if not battle:hasFortifications() or unit:getSide() ~= ENUM.BattleSide.defender then return end
		local n = 0
		for _, t in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:isTurret() and u:getSide() == unit:getSide() end)) do
			add(server, battle, t, { type = "PERCENTAGE_DAMAGE_BOOST", subtype = "damageTypeRanged", val = self.val or 25, stacking = "aomNorRlAlfar" }); n = n + 1
		end
		if n > 0 and real(server) then server:appendLog(battle, { append = { "core.bonus.AOM_NOR_RL_LOG.description.1" }, replaceNumbers = { n, self.val or 25 } }) end
	elseif self.mode == "ornlu" then
		local n = 0
		for _, v in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and not u:isTurret() and battle:isHostile(unit, u) end)) do
			local lv = v:getCreature():getLevel()
			if lv >= 1 and lv <= 3 then add(server, battle, v, { type = "AOM_NOR_RL_ORNLU", val = 1, hidden = true }); n = n + 1 end
		end
		if n > 0 and real(server) then server:appendLog(battle, { append = { "core.bonus.AOM_NOR_RL_LOG.description.2" }, replaceNumbers = { n } }) end
	end
	server:refreshBattleUnits(battle)
end

function Script:onActionFinished(server, battle, unit, other)
	if self.mode ~= "ragnarok" or not unit:isAlive() or unit:isTurret() or not leader(battle, unit, self.mode) then return end
	local side = unit:getSide()
	local dead = 0
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:getSide() == side and not u:isAlive() and not u:isGhost() end)) do
		if not u:isTurret() and not u:isClone() and not u:isSummoned() and not u:hasBonuses({ type = "SIEGE_WEAPON" }) then dead = dead + 1 end
	end
	local seen = DEAD[side] or 0
	if dead <= seen then return end
	DEAD[side] = dead
	local v = (self.val or 2) * (dead - seen)
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and not u:isTurret() and u:getSide() == side end)) do
		add(server, battle, u, { type = "PRIMARY_SKILL", subtype = "primarySkill.attack", val = v, stacking = "aomNorRlRagnarok" .. dead })
	end
	server:refreshBattleUnits(battle)
	if real(server) then server:appendLog(battle, { append = { "core.bonus.AOM_NOR_RL_LOG.description.3" }, replaceNumbers = { dead, (self.val or 2) * dead } }) end
end

return Script
