--!strict
-- Memuat Service (server) dan Controller (client) dengan siklus hidup yang sama:
--   1. require semua ModuleScript anak folder, urut nama
--   2. Init() satu per satu; tidak boleh yield
--   3. Start() masing-masing di thread sendiri; boleh yield

export type Module = {
	Init: ((self: any) -> ())?,
	Start: ((self: any) -> ())?,
}

export type Entry = {
	name: string,
	module: Module,
}

local Loader = {}

function Loader.load(folder: Instance, requireModule: (any) -> any): { Entry }
	local entries: { Entry } = {}

	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			local module = requireModule(child)
			assert(type(module) == "table", `Loader: {child.Name} harus mengembalikan tabel`)
			table.insert(entries, { name = child.Name, module = module })
		end
	end

	table.sort(entries, function(a, b)
		return a.name < b.name
	end)

	return entries
end

function Loader.run(entries: { Entry }, spawn: (...any) -> ...any)
	for _, entry in entries do
		local init = entry.module.Init
		if init then
			local thread = coroutine.create(init)
			local ok, message = coroutine.resume(thread, entry.module)
			if not ok then
				error(`Loader: {entry.name}.Init gagal: {message}`)
			end
			assert(coroutine.status(thread) == "dead", `Loader: {entry.name}.Init tidak boleh yield`)
		end
	end

	for _, entry in entries do
		local start = entry.module.Start
		if start then
			spawn(start, entry.module)
		end
	end
end

return table.freeze(Loader)
