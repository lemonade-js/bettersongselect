FilteringButton = class("FilteringButton", Entity)
local function tableLen(t)
	local count = 0
	for _ in pairs(t) do
		count = count + 1
	end
	return count
end
function FilteringButton:initialize(params)
	self.layer = 0 -- lower layers draw first
	self.upLayer = 0 -- lower upLayer updates first
	self.x = 0
	self.y = 0


	self.r = 0

	self.closedspr = sprites.songselect.filteringbutton
	self.openspr = sprites.songselect.backarrow
	self.skipRender = true
	self.skipUpdate = true
	self.hovered = false
    self.middleRadius = 24
	self.radius =0

	self.open = false

	Entity.initialize(self, params)

    self.arrowangle = 0 

	self.origx = self.x
	self.origy = self.y

	self.middleRect = { x = self.x - self.middleRadius, y = self.y - self.middleRadius, w = self.middleRadius * 2, h = self.middleRadius * 2 }


	self.locNames = {}
	for i, v in ipairs(cs.filterfuncs) do
		table.insert(self.locNames, loc.get(v.name))
	end
	
	cs.newrad = cs.newrad or 0
end

function FilteringButton:expand()
	self.open = true
	self.opening = true
    local newrad = 70
	flux.to(self, 10, {
		radius = newrad,
		x = newrad + self.origx,
		y = self.origy
	}):ease("outExpo"):oncomplete(function() self.opening = false end)

	-- Moves cranky to the right.
	if cs.p then
		cs.newrad = 100
		flux.to(cs.p, 10, {x = cs.p.x + cs.newrad}):ease("outExpo")
	end


end

function FilteringButton:contract()
	self.open = false
	self.opening = true
	flux.to(self, 10, {
		radius = 0,
		x = self.origx,
		y = self.origy,
	}):ease("outExpo"):oncomplete(function() self.opening = false end)

	if cs.p and cs.newrad ~= 0 then
		flux.to(cs, 10, {newrad = 0}):ease("outExpo")
	end

end


-- exponential decay function because lerp cant use dt
function FilteringButton:expDecay(from, to, ratio, dt)
    return from + (to - from) * (1 - math.exp(-ratio * dt))
end

function FilteringButton:expDecayAngle(from, to, ratio, dt)
    local diff = math.abs(from - to)
    if diff > 180 then
        if from < to then
            from = from + 360
        else
            to = to + 360
        end
    end
    local newangle = self:expDecay(from, to, ratio, dt)
    return newangle % 360

end

function FilteringButton:update(dt)
	if not cs.filterfuncs then return end
	self.hovered = false
	if self:isMouseOver() then
		self.hovered = true
	end

    if self.open then
        local targetAngle = 0

        if currentFiltering then
            targetAngle = (360 / tableLen(cs.filterfuncs)) * currentFiltering - 90
            targetAngle = targetAngle + (360 / tableLen(cs.filterfuncs)) / 2
            
        end


        self.arrowangle = self:expDecayAngle(self.arrowangle, targetAngle, 0.2, dt)
    end

	local analog = false
	
	if helpers.usingController() then
		if savedata.options.game.flipAnalog then
			if math.abs(maininput.config.joystick:getGamepadAxis("lefty")) > 0.1 or math.abs(maininput.config.joystick:getGamepadAxis("leftx")) > 0.1 then
				analog = true
			end
		else
			if math.abs(maininput.config.joystick:getGamepadAxis("righty")) > 0.1 or math.abs(maininput.config.joystick:getGamepadAxis("rightx")) > 0.1 then
				analog = true
			end
		end
	end


    if self.open and ((not self:isMouseOverMiddle() and self:isMouseOver() and mouse.pressed == 1) or analog) then
        self:updateSelection(dt)
    end

	if (mouse.pressed == -1 and self:isMouseOverMiddle()) then
		if self.open then
			self:contract()
		else
			self:expand()
		end
	end

    if mouse.pressed == 1 and not self:isMouseOver() and self.open then
        self:contract()

    end

end


function FilteringButton:updateSelection(dt)

    local slices = tableLen(cs.filterfuncs)
    local sliceAngle = 360 / slices

	local x,y,angle
   
	if maininput:getActiveDevice() == 'kbm' then
		x, y = mouse.rx, mouse.ry
		angle = math.atan2(y - self.y, x - self.x)
	else
		if savedata.options.game.flipAnalog then
			y = maininput.config.joystick:getGamepadAxis("lefty")
			x = maininput.config.joystick:getGamepadAxis("leftx")
		else
			y = maininput.config.joystick:getGamepadAxis("righty")
			x = maininput.config.joystick:getGamepadAxis("rightx")
		end
			angle = math.atan2(y, x)

		print(angle)
	end

	
	local curSel = cs.menuItems[cs.selection]

    for i = 1, slices do
        local midangle = math.rad(sliceAngle * ((i - 0.5)+1)) - math.pi / 2

        local dist = helpers.angdistancerad(angle, midangle)

        if dist < math.rad(sliceAngle / 2) then
            if currentFiltering ~= i then
                currentFiltering = i
                cs:filterItems(currentFiltering)
                cs:sortItems(currentSorting)
            else
				return
			end
        end
    end

		--cs:resetLevelPreload()
		te.play(sounds.click,"static",'sfx',0.5)


		-- calculate new cs.selection value
        cs.selection = 1
        cs.easedSelection = 1
        if cs.listEase then
            cs.listEase:stop()
        end
        cs:updateSelection()

end




function FilteringButton:isMouseOver()
	local x, y = mouse.rx, mouse.ry
	return helpers.distance({ x, y }, { self.x, self.y }) < self.radius
end

function FilteringButton:isMouseOverMiddle()
	local x, y = mouse.rx, mouse.ry
	return helpers.distance({ x, y }, { self.x, self.y }) < self.middleRadius
end



function FilteringButton:drawSlices(xOffset)
	local slices = tableLen(cs.filterfuncs)
	local sliceAngle = 360 / slices
	color("black")

	for i = 1, slices do
		local angle = math.rad(sliceAngle * i) - math.pi / 2

		local x1 = self.x + xOffset + 0
		local y1 = self.y + 0
		local x2 = self.x + xOffset + math.cos(angle) * self.radius
		local y2 = self.y + math.sin(angle) * self.radius

		love.graphics.line(x1, y1, x2, y2)

		if not self.opening then 
			-- names
			local name = self.locNames[i]
			local textr = math.rad(sliceAngle * i + sliceAngle / 2) - math.pi / 2

			love.graphics.setFont(fonts.main)

			local textsizex = love.graphics.getFont():getWidth(name)
			local textsizey = love.graphics.getFont():getHeight()

			local scalex = 1
			local scaley = 1

			local textx = (self.x + xOffset + math.cos(textr) * (self.radius / 1.5))
			local texty = (self.y + math.sin(textr) * (self.radius / 1.5))

			love.graphics.print(name, textx, texty, 0, scalex, scaley, textsizex / 2, textsizey / 2)
		end
	end
end

function FilteringButton:drawSelectionArrow(xOffset)

    color("black")

    local centerangle = math.rad(self.arrowangle) 
    local leftangle = centerangle - math.pi / 4
    local rightangle = centerangle + math.pi / 4

    
    -- triangle from center circle
    local x1 = self.x + xOffset + math.cos(centerangle) * self.middleRadius * 1.3
    local y1 = self.y + math.sin(centerangle) * self.middleRadius * 1.3
    local x2 = self.x + xOffset + math.cos(leftangle) * self.middleRadius
    local y2 = self.y + math.sin(leftangle) * self.middleRadius
    local x3 = self.x + xOffset + math.cos(rightangle) * self.middleRadius
    local y3 = self.y + math.sin(rightangle) * self.middleRadius
    love.graphics.polygon("fill", x1, y1, x2, y2, x3, y3)
   
end

function FilteringButton:draw(xOffset)
	if not xOffset then
		xOffset = 0
	end
	prof.push("filtering button draw")
	love.graphics.setLineWidth(2)
	
	color("white")
	love.graphics.rectangle("fill", self.middleRect.x + xOffset, self.middleRect.y, self.middleRadius *2 + self.radius, self.middleRect.h, 16,16)
	color("black")
	
	love.graphics.rectangle("line", self.middleRect.x + xOffset, self.middleRect.y, self.middleRadius*2+ self.radius, self.middleRect.h, 16,16)

	
	if self.opening or self.open then
		color("white")
		love.graphics.circle("fill", self.x + xOffset, self.y, self.radius)
		color("black")
		love.graphics.circle("line", self.x + xOffset, self.y, self.radius)
		color("black")
		self:drawSlices(xOffset)
		if not self.opening then
        	self:drawSelectionArrow(xOffset)
		end
		color("white")
		
    	love.graphics.circle("fill", self.x + xOffset, self.y, math.min(self.middleRadius, self.radius))
		color("black")
		love.graphics.setLineWidth(self:isMouseOverMiddle() and 3 or 2)
		love.graphics.circle("line", self.x + xOffset, self.y, math.min(self.middleRadius, self.radius))

	end
	

	
    



	

	--love.graphics.circle("line", self.x + xOffset, self.y, self.middleRadius)
	love.graphics.setLineWidth(1)


	color("white")
	--love.graphics.draw(self.spr, self.x + xOffset, self.y, math.rad(self.r), 1, 1, 8, 8)
	if self.open then
		love.graphics.draw(self.openspr, self.x + xOffset, self.y, 0, 1, 1, 8, 8)
	else
		love.graphics.draw(self.closedspr, self.x + xOffset+8, self.y, 0, 1, 1, 8, 8)
	end

	prof.pop("filtering button draw")
end

return FilteringButton
