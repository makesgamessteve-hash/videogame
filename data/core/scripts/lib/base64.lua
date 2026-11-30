-- Base64 (RFC 4648) for packing binary files (PNG, .vox) into JSON.
local base64 = {}
local A = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local INDEX = {}
for i = 1, 64 do INDEX[A:byte(i)] = i - 1 end

function base64.encode(s)
  local out = {}
  for i = 1, #s, 3 do
    local a, b, c = s:byte(i, i + 2)
    local n = a << 16 | (b or 0) << 8 | (c or 0)
    out[#out + 1] = A:sub((n >> 18) + 1, (n >> 18) + 1) .. A:sub((n >> 12 & 63) + 1, (n >> 12 & 63) + 1)
      .. (b and A:sub((n >> 6 & 63) + 1, (n >> 6 & 63) + 1) or "=") .. (c and A:sub((n & 63) + 1, (n & 63) + 1) or "=")
  end
  return table.concat(out)
end

-- Returns nil for anything that is not valid base64.
function base64.decode(s)
  if type(s) ~= "string" or #s % 4 ~= 0 then return nil end
  local out = {}
  for i = 1, #s, 4 do
    local pad = (s:sub(i + 2, i + 2) == "=" and 1 or 0) + (s:sub(i + 3, i + 3) == "=" and 1 or 0)
    if pad > 0 and i + 3 < #s then return nil end
    local n = 0
    for k = 0, 3 do
      local ch = s:byte(i + k)
      local v = INDEX[ch]
      if not v then
        if ch ~= 61 or k < 4 - pad then return nil end
        v = 0
      end
      n = n << 6 | v
    end
    out[#out + 1] = string.char(n >> 16 & 255, n >> 8 & 255, n & 255):sub(1, 3 - pad)
  end
  return table.concat(out)
end

return base64
