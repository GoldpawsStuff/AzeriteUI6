--[[

	The MIT License (MIT)

	Copyright (c) 2026 Lars Norberg

	Permission is hereby granted, free of charge, to any person obtaining a copy
	of this software and associated documentation files (the "Software"), to deal
	in the Software without restriction, including without limitation the rights
	to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
	copies of the Software, and to permit persons to whom the Software is
	furnished to do so, subject to the following conditions:

	The above copyright notice and this permission notice shall be included in all
	copies or substantial portions of the Software.

	THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
	IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
	FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
	AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
	LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
	OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
	SOFTWARE.

--]]
local _, ns = ...
local oUF = ns.oUF or oUF

-- Classic oUF parents new frames to its own frame,
-- but that frame hasn't had its points set.
-- This messes up our movable frame system.
local SetAllParentPoints = function(self, anchorFrame)
	anchorFrame = anchorFrame or UIParent
	local parent = self:GetParent()
	if (parent ~= anchorFrame) then
		parent:ClearAllPoints()
		parent:SetAllPoints(anchorFrame)
	end
end

-- A SetPoint variation that ignores the frame scale
-- and positions relative to the parent's scale instead.
local SetPointScaledToParent = function(self, arg1, arg2, arg3, arg4, arg5, ...)
	local scale = self:GetScale() or 1

	if (type(arg2) == "number") then arg2 = arg2/scale end
	if (type(arg3) == "number") then arg3 = arg3/scale end
	if (type(arg4) == "number") then arg4 = arg4/scale end
	if (type(arg5) == "number") then arg5 = arg5/scale end

	self:SetPoint(arg1, arg2, arg3, arg4, arg5, ...)
end

local methods = {
	SetAllParentPoints = SetAllParentPoints,
	SetPointScaledToParent = SetPointScaledToParent
}

local frame_mt = getmetatable(CreateFrame("Frame")).__index

for method,func in next,methods do
	frame_mt[method] = func
end

local frame = EnumerateFrames()
while (frame) do
	for method,func in next,methods do
		if (not frame[method]) then
			frame[method] = func
		end
	end
    frame = EnumerateFrames(frame)
end
