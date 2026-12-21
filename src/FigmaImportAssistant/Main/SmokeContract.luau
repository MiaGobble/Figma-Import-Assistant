-- Pure open-contract for the main plugin widget. Used by SmokeOpen at boot and by lune tests.
local SmokeContract = {}

SmokeContract.MainWidgetTitle = "Figma Importer Assistant"

-- Labels that must exist after Interface.Init (home + editor are both built).
SmokeContract.RequiredLabels = {
	"Welcome to Figma Importer Assistant!",
	"You need to download and enable the sync host to use all features. Visit the below link to learn more:",
	"Not using sync mode right now? Open the editor and use opportunistic mode.",
	"Ready for an import from the Figma plugin",
	"Open Editor",
	"Sync Settings",
	"Auto-approve sync requests",
	"Need help? Copy the guide link:",
	"Back to Home",
	"Figma Properties",
	"Settings",
	"Aspect Ratio Constraint",
	"Clip Descendants",
	"UI Shadows",
	"Instance Building",
	"Convert Selected",
	"To CanvasGroup",
	"Image Mapping",
	"Open Image Mapping",
	"Back to Editor",
	"Opportunistic Import",
	"Import Now",
	"Infer Aspect Ratio",
	"Default Middle Anchor",
	"Top-Level Constraints",
	"Infer Frames",
	"Infer Text",
	"Scale Text",
	"Infer Opacity",
	"Infer Strokes",
	"Infer Color",
	"Infer Layout",
	"Infer Corners",
	"Clip Frames",
	"Rounded As CanvasGroup",
	"Infer Gradients",
}

function SmokeContract.FindMissingLabels(presentTexts : {[string] : boolean}) : {string}
	local Missing = {}

	for _, label in SmokeContract.RequiredLabels do
		if not presentTexts[label] then
			table.insert(Missing, label)
		end
	end

	return Missing
end

function SmokeContract.IsOpenHealthy(presentTexts : {[string] : boolean}) : boolean
	return #SmokeContract.FindMissingLabels(presentTexts) == 0
end

return SmokeContract
