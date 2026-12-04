-- Runtime smoke check: main DockWidget built without missing required UI.
local SmokeContract = require(script.Parent.SmokeContract)

local function CollectPresentTexts(root : Instance) : {[string] : boolean}
	local Present = {}

	for _, descendant in root:GetDescendants() do
		if descendant:IsA("TextLabel") or descendant:IsA("TextButton") or descendant:IsA("TextBox") then
			local Text = descendant.Text

			if type(Text) == "string" and Text ~= "" then
				Present[Text] = true
			end
		end
	end

	return Present
end

-- Returns true on success; errors if the widget is missing required open UI.
return function(widget : Instance?) : boolean
	if widget == nil then
		error("SmokeOpen: plugin widget is nil (Interface.Init did not create a DockWidget)")
	end

	local Missing = SmokeContract.FindMissingLabels(CollectPresentTexts(widget))

	if #Missing > 0 then
		error(`SmokeOpen: plugin opened with missing UI labels: {table.concat(Missing, ", ")}`)
	end

	return true
end
