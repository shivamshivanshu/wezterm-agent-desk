local M = {}
function M.clean(s)
	if type(s) ~= "string" then
		return ""
	end
	return (
		s:gsub("\27%].-\7", "")
			:gsub("\27%].-\27\\", "")
			:gsub("\27%[[%d;?]*[%a]", "")
			:gsub("\194[\128-\159]", "")
			:gsub("[%z\1-\31\127]", "")
	)
end
function M.bounded(s, n)
	local clean = M.clean(s)
	local stop = utf8.offset(clean, n + 1)
	return stop and clean:sub(1, stop - 1) or clean
end
return M
