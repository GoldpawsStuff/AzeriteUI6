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

ns.IsDateInRange = function(day1, month1, year1, day2, month2, year2)
	local now = time()
	local first = time({ year = year1, month = month1, day = day1, hour = 0, min = 0, sec = 0 })
	local last = time({ year = year2, month = month2, day = day2, hour = 23, min = 59, sec = 59 })
	return now >= first and now <= last
end

ns.IsSnowing = function()
	local year = tonumber(date("%Y"))
	--return ns.IsDateInRange(1,12,year-1,2,1,year) or ns.IsDateInRange(1,12,year,2,1,year+1)
	return ns.IsDateInRange(16,12,year-1, 2,1,year) or ns.IsDateInRange(16,12,year, 2,1,year+1)
end

ns.IsWholesome = function()
	local year = tonumber(date("%Y"))
	return ns.IsDateInRange(9,2,year, 23,2,year)
end
