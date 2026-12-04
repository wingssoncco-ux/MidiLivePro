-- Run inside Kontakt with Developer Options enabled.
-- Select rack slot (1-based), not MIDI channel.
local slot = 1
local names = {}
for _, idx in ipairs(Kontakt.get_instrument_indices()) do
  if math.floor(idx / 128) == slot - 1 then
    names[idx % 128] = Kontakt.get_instrument_name(idx)
  end
end
local count = 0
for _ in pairs(names) do count = count + 1 end
assert(count > 0, "Selected rack slot is empty")
local path = assert(os.getenv("TEMP")) .. "/MidiLivePro-names.tsv"
local f = assert(io.open(path .. ".tmp", "wb"))
for i=0,127 do
  local name = (names[i] or ""):gsub("[\r\n\t]", " ")
  f:write(i, "\t", name, "\n")
end
f:close()
os.remove(path)
assert(os.rename(path .. ".tmp", path))
print("MIDI LIVE PRO: exported " .. count .. " names to " .. path)
