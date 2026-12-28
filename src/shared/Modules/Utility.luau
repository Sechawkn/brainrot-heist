--!strict
-- Fungsi bantu untuk tabel. Tidak bergantung pada API Roblox.

local Utility = {}

-- Menyalin tabel beserta isinya. Key dan metatable tidak ikut disalin.
-- Referensi melingkar dan tabel yang dipakai bersama tetap dipertahankan.
function Utility.deepCopy<T>(value: T): T
	local copies: { [any]: any } = {}

	local function copy(item: any): any
		if type(item) ~= "table" then
			return item
		end
		if copies[item] then
			return copies[item]
		end

		local result: { [any]: any } = {}
		copies[item] = result
		for key, child in pairs(item :: { [any]: any }) do
			result[key] = copy(child)
		end
		return result
	end

	return copy(value)
end

-- Membekukan tabel beserta semua tabel di dalamnya (mengubah tabel asli).
function Utility.deepFreeze<T>(value: T): T
	local visited: { [any]: boolean } = {}

	local function freeze(item: any)
		if type(item) ~= "table" or visited[item] then
			return
		end
		visited[item] = true

		for _, child in pairs(item :: { [any]: any }) do
			freeze(child)
		end
		if not table.isfrozen(item) then
			table.freeze(item)
		end
	end

	freeze(value)
	return value
end

-- Mengisi key yang belum ada di target dengan salinan nilai dari template.
-- Nilai yang sudah ada tidak ditimpa. Target diubah langsung.
function Utility.reconcile(target: { [any]: any }, template: { [any]: any }): { [any]: any }
	for key, default in pairs(template) do
		local current = target[key]
		if current == nil then
			target[key] = Utility.deepCopy(default)
		elseif type(current) == "table" and type(default) == "table" then
			Utility.reconcile(current, default)
		end
	end
	return target
end

return table.freeze(Utility)
