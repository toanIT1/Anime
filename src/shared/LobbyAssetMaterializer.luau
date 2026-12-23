--!strict

local LobbyAssetMaterializer = {}

type StyleEntry = {
	pattern: string,
	material: Enum.Material,
	color: Color3,
}

local STYLES: { StyleEntry } = {
	{ pattern = "Astral_Orrery_Core", material = Enum.Material.Neon, color = Color3.fromHex("#B8860B") },
	{ pattern = "_Core_Crystal", material = Enum.Material.Neon, color = Color3.fromHex("#B8860B") },
	{ pattern = "_Marble", material = Enum.Material.Marble, color = Color3.fromHex("#EAE7E1") },
	{ pattern = "_Slate", material = Enum.Material.Slate, color = Color3.fromHex("#1F2A44") },
	{ pattern = "_Gold", material = Enum.Material.Metal, color = Color3.fromHex("#D4AF6A") },
	{ pattern = "_Ring1", material = Enum.Material.Metal, color = Color3.fromHex("#D4AF6A") },
	{ pattern = "_Ring2", material = Enum.Material.Metal, color = Color3.fromHex("#D4AF6A") },
	{ pattern = "_Ring3", material = Enum.Material.Metal, color = Color3.fromHex("#D4AF6A") },
	{ pattern = "_Crystal", material = Enum.Material.Neon, color = Color3.fromHex("#7DD3FC") },
	{ pattern = "_Wood", material = Enum.Material.Wood, color = Color3.fromHex("#5C4033") },
}

function LobbyAssetMaterializer.Apply(model: Instance): number
	local count = 0
	for _, descendant in model:GetDescendants() do
		if not descendant:IsA("MeshPart") then
			continue
		end
		descendant.Anchored = true
		local name = descendant.Name
		local parentName = if descendant.Parent then descendant.Parent.Name else ""
		for _, entry in STYLES do
			if string.find(name, entry.pattern, 1, true) or string.find(parentName, entry.pattern, 1, true) then
				descendant.Material = entry.material
				descendant.Color = entry.color
				count += 1
				break
			end
		end
	end
	return count
end

return LobbyAssetMaterializer
