local SettingCatalog = {}

-- Constants
const SYNC_OPTIONS = {
	{
		Key = "KeepAspectRatio",
		Title = "Infer Aspect Ratio",
		Description = "Adds aspect-ratio constraints from Figma size.",
	},
	{
		Key = "DefaultMiddleAnchor",
		Title = "Default Middle Anchor",
		Description = "Uses 0.5, 0.5 anchors (helps rotated / centered layouts).",
	},
	{
		Key = "TopLevelConstraints",
		Title = "Top-Level Constraints",
		Description = "Only applies aspect ratio and middle anchor to the import root, not children.",
	},
	{
		Key = "ImportFramesAsFrames",
		Title = "Infer Frames",
		Description = "FRAME / GROUP nodes become Frame instead of ImageLabel.",
	},
	{
		Key = "ImportTextAsText",
		Title = "Infer Text",
		Description = "TEXT nodes become TextLabel instead of ImageLabel.",
	},
	{
		Key = "ScaleText",
		Title = "Scale Text",
		Description = "Sets TextScaled and vertical padding so text keeps its Figma size as the UI resizes.",
	},
	{
		Key = "RespectFrameOpacity",
		Title = "Infer Opacity",
		Description = "Applies Figma fill / layer opacity to backgrounds.",
	},
	{
		Key = "ImportStrokesAsUIStroke",
		Title = "Infer Strokes",
		Description = "Creates UIStroke from visible Figma strokes.",
	},
	{
		Key = "ApplyBackgroundColor",
		Title = "Infer Color",
		Description = "Applies solid fill color as BackgroundColor3.",
	},
	{
		Key = "ApplyAutoLayout",
		Title = "Infer Layout",
		Description = "Builds UIListLayout and padding from Figma auto layout.",
	},
	{
		Key = "RespectCornerRadius",
		Title = "Infer Corners",
		Description = "Creates UICorner (uniform or per-corner radii).",
	},
	{
		Key = "ClipImportedFrames",
		Title = "Clip Frames",
		Description = "Sets ClipsDescendants from Figma clip / rounded hosts.",
	},
	{
		Key = "RoundedFramesAsCanvasGroups",
		Title = "Rounded As CanvasGroup",
		Description = "Upgrades rounded frames to CanvasGroup (still runs when shadowed).",
	},
	{
		Key = "UseUIShadows",
		Title = "UI Shadows",
		Description = "Maps Figma drop shadows and inner shadows to native UIShadow.",
	},
	{
		Key = "UseUIGradients",
		Title = "Infer Gradients",
		Description = "Maps gradient fills to UIGradient.",
	},
	{
		Key = "AutoApproveSyncRequests",
		Title = "Auto-approve sync requests",
		Description = "Accepts sync imports immediately without the 15s queue.",
	},
}

const EDITOR_OPTIONS = {
	{
		Key = "KeepAspectRatio",
		Title = "Aspect Ratio Constraint",
		Description = "Keep the Figma aspect ratio on the selected instance.",
	},
	{
		Key = "ClipDescendants",
		Title = "Clip Descendants",
		Description = "Clip children to the instance bounds.",
	},
	{
		Key = "UseUIShadows",
		Title = "UI Shadows",
		Description = "Prefer native UIShadow for drop shadows on this instance.",
	},
}

const CREATE_TYPES = {
	{"ImageLabel", "New ImageLabel"},
	{"ImageButton", "New ImageButton"},
	{"TextLabel", "New TextLabel"},
	{"TextButton", "New TextButton"},
	{"TextBox", "New TextBox"},
	{"Frame", "New Frame"},
	{"ScrollingFrame", "New ScrollingFrame"},
	{"UICorner", "New UICorner"},
	{"UIStroke", "New UIStroke"},
}

const CONVERT_TYPES = {
	{"ImageLabel", "To ImageLabel"},
	{"ImageButton", "To ImageButton"},
	{"Frame", "To Frame"},
	{"TextLabel", "To TextLabel"},
	{"TextButton", "To TextButton"},
	{"TextBox", "To TextBox"},
	{"ScrollingFrame", "To ScrollingFrame"},
	{"CanvasGroup", "To CanvasGroup"},
}

const PROPERTY_ROWS = {
	{
		{"XPosition", "X Position"},
		{"YPosition", "Y Position"},
	},
	{
		{"Width", "Width"},
		{"Height", "Height"},
	},
	{
		{"Name", "Name"},
		{"ImageId", "Image Id"},
	},
	{
		{"AnchorPointX", "Anchor Point X"},
		{"AnchorPointY", "Anchor Point Y"},
	},
	{
		{"Rotation", "Rotation"},
		{"ShadowRadius", "Shadow Radius"},
	},
	{
		{"StrokeThickness", "Stroke Thickness"},
		{"ShadowX", "Shadow X Offset"},
	},
	{
		{"ShadowY", "Shadow Y Offset"},
		{"ShadowSpread", "Shadow Spread"},
	},
}

function SettingCatalog.GetSyncOptions()
	return SYNC_OPTIONS
end

function SettingCatalog.GetEditorOptions()
	return EDITOR_OPTIONS
end

function SettingCatalog.GetCreateTypes()
	return CREATE_TYPES
end

function SettingCatalog.GetConvertTypes()
	return CONVERT_TYPES
end

function SettingCatalog.GetPropertyRows()
	return PROPERTY_ROWS
end

return SettingCatalog
