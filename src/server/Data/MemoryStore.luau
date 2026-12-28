--!strict
-- Pengganti DataStore di memori untuk Studio dan unit test. Data hilang saat server berhenti.

local MemoryStore = {}

function MemoryStore.new(copy: (value: any) -> any)
	local records: { [string]: any } = {}
	local store = {}

	function store.UpdateAsync(_self: any, key: string, transform: (old: any) -> any): any
		local result = transform(copy(records[key]))
		if result == nil then
			return nil
		end
		records[key] = copy(result)
		return copy(result)
	end

	-- Hanya untuk test.
	store.records = records

	return store
end

return table.freeze(MemoryStore)
