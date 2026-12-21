local Creator = {}

-- Constants
const SIZE_DERIVATIVE_REF = Vector2.new(1920, 1080)
const CORNER_NAMES = {"TopLeft", "TopRight", "BottomRight", "BottomLeft"}

-- Imports
local Applicator = require(script.Parent.Applicator)
local AppImportInterpreter = require(script.Parent.AppImportInterpreter)
local FontLineRatios = require(script.Parent.FontLineRatios)
local Pure = require(script.Parent.Parent.Pure)
local Utility = require(script.Parent.Parent.Utility)

local function InterpretActions(name : string) : ({[string] : boolean}, string)
	return AppImportInterpreter.GetActionsFromName(name)
end

local function Clamp(value : number, minimum : number, maximum : number) : number
	return math.max(minimum, math.min(maximum, value))
end

local function ToScaleFromPixels(pixels : number, axisSize : number) : number
	local SafeAxis = tonumber(axisSize) or 0

	if SafeAxis <= 0 then
		return 0
	end

	return Clamp((tonumber(pixels) or 0) / SafeAxis, 0, 1)
end

-- Offset (Figma px), not Scale. Scale from AbsoluteSize at import is wrong when
-- layout is still the default 100×100 or the ScreenGui is smaller than FigmaSize;
-- thin bars then keep a tiny Scale and look nearly square. Offset keeps the design
-- radius in pixels. Stroke-aware boost is applied by Pure.ToEffectiveCornerPixels.
local function ToCornerUDim(pixels : number) : UDim
	return UDim.new(0, math.max(0, tonumber(pixels) or 0))
end

local function ToScaledStrokeThickness(strokePixels : number, sizeX : number, sizeY : number, gui : ScreenGui, textSize : number?) : number
	local ViewportSize = gui:GetAttribute("FigmaSize") or SIZE_DERIVATIVE_REF
	local ViewportMinAxis = math.min(ViewportSize.X, ViewportSize.Y)

	return Pure.ToScaledStrokeThickness(strokePixels, sizeX, sizeY, ViewportMinAxis, textSize)
end

local function ApplyImportedTextProperties(object : Instance, child : {[string] : any}, gui : ScreenGui)
	local RespectText = gui:GetAttribute("FigmaSetting_ImportTextAsText") ~= false
	local ScaleText = gui:GetAttribute("FigmaSetting_ScaleText") ~= false

	if not RespectText then
		return
	end

	if not (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		return
	end

	-- Shared text props across TextLabel / TextButton / TextBox; cast to one concrete type for Luau.
	local TextObject = object :: TextLabel
	TextObject.Text = child.Text or TextObject.Text
	local BaseTextSize = tonumber(child.TextSize) or TextObject.TextSize
	TextObject.TextSize = BaseTextSize
	TextObject.TextColor3 = child.TextColor or TextObject.TextColor3
	TextObject.TextXAlignment = Enum.TextXAlignment[Pure.MapFigmaTextXAlignment(child.TextAlignHorizontal)]
	TextObject.TextYAlignment = Enum.TextYAlignment[Pure.MapFigmaTextYAlignment(child.TextAlignVertical)]

	local FontFamily = Pure.ResolveFontFamily(child.TextFontFamily, FontLineRatios)
	local WeightName, StyleName = Pure.MapFigmaFontFace(child.TextFontStyle)
	TextObject.FontFace = Font.fromName(FontFamily, Enum.FontWeight[WeightName], Enum.FontStyle[StyleName])

	TextObject.TextScaled = ScaleText

	if not ScaleText then
		TextObject.LineHeight = if child.TextLineHeight then child.TextLineHeight / BaseTextSize else 1

		return
	end

	local NaturalLineHeight = BaseTextSize * FontLineRatios[FontFamily]
	local LineHeight = child.TextLineHeight or NaturalLineHeight
	TextObject.LineHeight = LineHeight / NaturalLineHeight

	local BoxWidth = tonumber(child.Size.X) or 0
	local BoxHeight = tonumber(child.Size.Y) or 0
	local Bounds = Utility.GetTextBounds(TextObject, NaturalLineHeight, BoxWidth)

	if not Bounds or BoxHeight <= 0 then
		return
	end

	local WrappedLines = math.round(Bounds.Y / NaturalLineHeight)
	local PaddingTop, PaddingBottom = Pure.GetTextPadding(BoxHeight, LineHeight, NaturalLineHeight, WrappedLines, TextObject.TextYAlignment.Name)

	local Padding = Instance.new("UIPadding")
	Padding.Name = "FigmaTextPadding"
	Padding.PaddingTop = UDim.new(PaddingTop / BoxHeight, 0)
	Padding.PaddingBottom = UDim.new(PaddingBottom / BoxHeight, 0)
	Padding.Parent = TextObject
end

local FIGMA_UI_GRADIENT_NAME = "FigmaUIGradient"

local function MapGradientType(typeName : unknown) : Enum.GradientType
	local Name = tostring(typeName or "Linear")

	if Name == "Radial" then
		return Enum.GradientType.Radial
	end

	if Name == "Conical" then
		return Enum.GradientType.Conical
	end

	if Name == "Elliptical" then
		return Enum.GradientType.Elliptical
	end

	return Enum.GradientType.Linear
end

local function CanHostUIGradient(object : Instance) : boolean
	-- Image classes keep their own paint; ScrollingFrame/TextBox do not support UIGradient.
	if object:IsA("ImageLabel") or object:IsA("ImageButton") then
		return false
	end

	if object:IsA("ScrollingFrame") or object:IsA("TextBox") then
		return false
	end

	return object:IsA("Frame")
		or object:IsA("CanvasGroup")
		or object:IsA("TextLabel")
		or object:IsA("TextButton")
		or object:IsA("ViewportFrame")
end

local function SyncUIGradient(object : Instance, gradient : {[string] : any}?, useUIGradients : boolean)
	local Existing = object:FindFirstChild(FIGMA_UI_GRADIENT_NAME)

	if not Existing or not Existing:IsA("UIGradient") then
		Existing = object:FindFirstChildOfClass("UIGradient")
	end

	local ShouldApply = useUIGradients and CanHostUIGradient(object) and Pure.HasGradient(gradient)

	if not ShouldApply then
		if Existing then
			Existing:Destroy()
		end

		return
	end

	if not Existing then
		Existing = Instance.new("UIGradient")
		Existing.Name = FIGMA_UI_GRADIENT_NAME
		Existing.Parent = object
	end

	if not Existing:IsA("UIGradient") or not gradient then
		return
	end

	local ColorKeypoints = {}
	local TransparencyKeypoints = {}
	local Colors = gradient.Colors or {}
	local Transparencies = gradient.Transparencies or {}

	for _, stop in Colors do
		table.insert(ColorKeypoints, ColorSequenceKeypoint.new(
			math.clamp(tonumber(stop.Time) or 0, 0, 1),
			Color3.new(tonumber(stop.R) or 0, tonumber(stop.G) or 0, tonumber(stop.B) or 0)
		))
	end

	for _, stop in Transparencies do
		table.insert(TransparencyKeypoints, NumberSequenceKeypoint.new(
			math.clamp(tonumber(stop.Time) or 0, 0, 1),
			math.clamp(tonumber(stop.Transparency) or 0, 0, 1)
		))
	end

	Existing.Type = MapGradientType(gradient.Type)
	Existing.Rotation = tonumber(gradient.Rotation) or 0
	Existing.Offset = Vector2.new(0, 0)
	Existing.Color = ColorSequence.new(ColorKeypoints)
	Existing.Transparency = NumberSequence.new(TransparencyKeypoints)
	Existing.Enabled = true
end

local function ApplyImportEnhancements(object : Instance, child : {[string] : any}, gui : ScreenGui)
	local RespectProperties = gui:GetAttribute("FigmaSetting_ApplyBackgroundColor") ~= false
	local RespectStroke = gui:GetAttribute("FigmaSetting_ImportStrokesAsUIStroke") ~= false
	local RespectAutoLayout = gui:GetAttribute("FigmaSetting_ApplyAutoLayout") ~= false
	local UseUIGradients = gui:GetAttribute("FigmaSetting_UseUIGradients") ~= false

	if object:IsA("TextLabel") then
		object.BackgroundTransparency = 1
	end

	if RespectProperties and (object:IsA("Frame") or object:IsA("CanvasGroup")) then
		local StyledBackground = object :: Frame
		StyledBackground.BackgroundTransparency = 1 - (child.Opacity or 1)
		StyledBackground.BorderSizePixel = 0
		StyledBackground.BackgroundColor3 = child.Color or Color3.fromRGB(255, 255, 255)
	end

	SyncUIGradient(object, child.Gradient, UseUIGradients)

	if object:IsA("GuiObject") then
		local ExistingStroke = object:FindFirstChildOfClass("UIStroke")
		local IsImageClass = object:IsA("ImageLabel") or object:IsA("ImageButton")

		if IsImageClass then
			if ExistingStroke then
				ExistingStroke:Destroy()
			end
		elseif child.HasStroke and RespectStroke then
			if not ExistingStroke then
				ExistingStroke = Instance.new("UIStroke")
				ExistingStroke.Parent = object
			end

			local IsTextClass = object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")
			local StrokeTextSize = if IsTextClass then tonumber(child.TextSize) else nil

			ExistingStroke.ApplyStrokeMode = if IsTextClass
				then Enum.ApplyStrokeMode.Contextual
				else Enum.ApplyStrokeMode.Border
			ExistingStroke.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
			ExistingStroke.BorderStrokePosition = Enum.BorderStrokePosition.Outer
			ExistingStroke.LineJoinMode = Enum.LineJoinMode.Round
			ExistingStroke.Thickness = ToScaledStrokeThickness(
				tonumber(child.Stroke) or 1,
				tonumber(child.Size and child.Size.X) or 0,
				tonumber(child.Size and child.Size.Y) or 0,
				gui,
				StrokeTextSize
			)
			ExistingStroke.Color = child.StrokeColor or child.Color or Color3.fromRGB(255, 255, 255)
		elseif ExistingStroke then
			ExistingStroke:Destroy()
		end
	end

	if child.HasAutoLayout and RespectAutoLayout and object:IsA("GuiObject") then
		local ExistingLayout = object:FindFirstChildOfClass("UIListLayout")

		if not ExistingLayout then
			ExistingLayout = Instance.new("UIListLayout")
			ExistingLayout.Parent = object
		end

		local IsHorizontal = child.LayoutMode == "HORIZONTAL"
		ExistingLayout.SortOrder = Enum.SortOrder.LayoutOrder
		ExistingLayout.FillDirection = if IsHorizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
		ExistingLayout.Wraps = child.LayoutWrap == "WRAP"
		local ContainerSize = child.CanvasSize or child.Size
		local ContainerWidth = tonumber(ContainerSize and ContainerSize.X) or 0
		local ContainerHeight = tonumber(ContainerSize and ContainerSize.Y) or 0
		local LayoutAxisSize = if IsHorizontal then ContainerWidth else ContainerHeight
		ExistingLayout.Padding = UDim.new(ToScaleFromPixels(tonumber(child.LayoutSpacing) or 0, LayoutAxisSize), 0)

		-- Disable flex sizing to avoid unexpected shrinking/growing of auto layout children.
		ExistingLayout.HorizontalFlex = Enum.UIFlexAlignment.None
		ExistingLayout.VerticalFlex = Enum.UIFlexAlignment.None

		local PrimaryAlignment = child.PrimaryAxisAlignItems

		if PrimaryAlignment == "MIN" then
			ExistingLayout.HorizontalAlignment = if IsHorizontal then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center
			ExistingLayout.VerticalAlignment = if IsHorizontal then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top
		elseif PrimaryAlignment == "CENTER" then
			ExistingLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			ExistingLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		elseif PrimaryAlignment == "MAX" then
			ExistingLayout.HorizontalAlignment = if IsHorizontal then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Center
			ExistingLayout.VerticalAlignment = if IsHorizontal then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Bottom
		end

		local CounterAlignment = child.CounterAxisAlignItems

		if CounterAlignment == "MIN" then
			if IsHorizontal then
				ExistingLayout.VerticalAlignment = Enum.VerticalAlignment.Top
			else
				ExistingLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
			end
		elseif CounterAlignment == "CENTER" then
			if IsHorizontal then
				ExistingLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			else
				ExistingLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			end
		elseif CounterAlignment == "MAX" then
			if IsHorizontal then
				ExistingLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
			else
				ExistingLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
			end
		end

		local ExistingPadding = object:FindFirstChildOfClass("UIPadding")

		if not ExistingPadding then
			ExistingPadding = Instance.new("UIPadding")
			ExistingPadding.Parent = object
		end

		local PaddingTop = tonumber(child.LayoutPaddingTop) or tonumber(child.LayoutPadding) or 0
		local PaddingBottom = tonumber(child.LayoutPaddingBottom) or tonumber(child.LayoutPadding) or 0
		local PaddingLeft = tonumber(child.LayoutPaddingLeft) or tonumber(child.LayoutPadding) or 0
		local PaddingRight = tonumber(child.LayoutPaddingRight) or tonumber(child.LayoutPadding) or 0

		ExistingPadding.PaddingTop = UDim.new(ToScaleFromPixels(PaddingTop, ContainerHeight), 0)
		ExistingPadding.PaddingBottom = UDim.new(ToScaleFromPixels(PaddingBottom, ContainerHeight), 0)
		ExistingPadding.PaddingLeft = UDim.new(ToScaleFromPixels(PaddingLeft, ContainerWidth), 0)
		ExistingPadding.PaddingRight = UDim.new(ToScaleFromPixels(PaddingRight, ContainerWidth), 0)

		object:SetAttribute("FigmaAutoLayoutPaddingTop", PaddingTop)
		object:SetAttribute("FigmaAutoLayoutPaddingBottom", PaddingBottom)
		object:SetAttribute("FigmaAutoLayoutPaddingLeft", PaddingLeft)
		object:SetAttribute("FigmaAutoLayoutPaddingRight", PaddingRight)
	end
end

local function ApplyCornerRadii(object : Instance, cornerRadii : {[string] : any}, strokePixels : number, strokeAlign : string?)
	local Corner = object:FindFirstChildOfClass("UICorner")

	if not Corner then
		Corner = Instance.new("UICorner")
		Corner.Parent = object
	end

	if cornerRadii.Uniform then
		Corner.CornerRadius = ToCornerUDim(Pure.ToEffectiveCornerPixels(cornerRadii.Max, strokePixels, strokeAlign))

		return
	end

	-- Set individual corners only; writing CornerRadius overwrites all four.
	for _, cornerName in CORNER_NAMES do
		Corner[`{cornerName}Radius`] = ToCornerUDim(Pure.ToEffectiveCornerPixels(cornerRadii[cornerName], strokePixels, strokeAlign))
	end
end

-- Image PNGs include their stroke and shadow, so clipping one would let children paint
-- over its border. Children that spill out get a CanvasGroup the size of the content box,
-- and children flush in a rounded corner are rounded to match.
local function ClipImageChildren(host : {[string] : any})
	for _, child in host.Children.Root do
		if Pure.IsOverflowing(host, child) then
			child.ClipHost = if host.HasAutoLayout then nil else host
		elseif not child.IsText then
			child.CornerRadii = Pure.InheritCornerRadii(host, child)
		end
	end
end

local function CreateClipGroup(parent : Instance, host : {[string] : any}, layoutOrder : number, isRounded : boolean) : CanvasGroup
	local ClipGroup = Instance.new("CanvasGroup")
	ClipGroup.BackgroundTransparency = 1
	ClipGroup.Parent = parent

	Applicator.ApplyChangesFromData(ClipGroup, {
		Name = "FigmaClipGroup",
		Size = host.Size,
		PositionSource = "relativeTransform",
		RelativeTransform = {{1, 0, 0}, {0, 1, 0}},
		LayoutOrder = layoutOrder,
		Settings = {
			IsAspectRatioConstrained = false,
			ClipDescendants = true,
		},
	})

	if isRounded and Pure.HasCornerRadius(host.CornerRadii) then
		ApplyCornerRadii(ClipGroup, host.CornerRadii, 0)
	end

	return ClipGroup
end

-- Roblox scales CanvasSize with the ScrollingFrame's parent, and defaults it to double.
local function ApplyCanvasSize(scrollingFrame : ScrollingFrame, child : {[string] : any})
	local Canvas = Pure.GetScrollCanvas(child)
	local IsWide = Canvas.X > child.Size.X
	local IsTall = Canvas.Y > child.Size.Y

	child.CanvasSize = Canvas
	scrollingFrame:SetAttribute("FigmaCanvasSize", Vector2.new(Canvas.X, Canvas.Y))
	scrollingFrame.CanvasSize = UDim2.fromScale(
		if IsWide then scrollingFrame.Size.X.Scale * Canvas.X / child.Size.X else 0,
		if IsTall then scrollingFrame.Size.Y.Scale * Canvas.Y / child.Size.Y else 0
	)
end

local function CreateRecursive(parent : Instance, data : {[string] : any}, isTopLevel : boolean?)
	local Gui = if parent:IsA("ScreenGui") then parent else parent:FindFirstAncestorWhichIsA("ScreenGui")

	if not Gui then
		warn(`Auto import parent must be a ScreenGui or under one\n{debug.traceback()}`)
		return
	end

	local ClipImportedFrames = Gui:GetAttribute("FigmaSetting_ClipImportedFrames") ~= false
	local RoundedFramesAsCanvasGroups = Gui:GetAttribute("FigmaSetting_RoundedFramesAsCanvasGroups") == true
	local RespectCornerRadius = Gui:GetAttribute("FigmaSetting_RespectAutoImportCornerRadius") ~= false
	local UseUIShadows = Gui:GetAttribute("FigmaSetting_UseUIShadows") ~= false
	local TopLevelConstraints = Gui:GetAttribute("FigmaSetting_TopLevelConstraints") ~= false
	local ApplyLayoutConstraints = (not TopLevelConstraints) or (isTopLevel == true)

	local Root = data and data.Root

	if type(Root) ~= "table" then
		return
	end

	for _, child in Root do
		child.Settings = child.Settings or {}
		child.Settings.UseUIShadows = UseUIShadows

		local IsVectorShape = child.IsVectorShape == true or Pure.IsVectorShapeType(child.RawType)

		if ApplyLayoutConstraints then
			child.Settings.IsAspectRatioConstrained = Gui:GetAttribute("FigmaSetting_IsAspectRatioConstrained") ~= false

			if Gui:GetAttribute("FigmaSetting_DefaultMiddleAnchor") == true then
				child.AnchorPoint = {
					X = 0.5,
					Y = 0.5,
				}
			end
		else
			child.Settings.IsAspectRatioConstrained = false
		end

		-- Vector rasters always use middle anchor so rotation / expanded stroke
		-- bounds stay centered, even when Default Middle Anchor or Top-Level
		-- Constraints would leave children at 0,0.
		if IsVectorShape then
			child.AnchorPoint = {
				X = 0.5,
				Y = 0.5,
			}
		end

		local Actions, Name = InterpretActions(child.Name)

		if Actions.Continue then
			continue
		end

		local Object

		for action in Actions do
			if action:find("Class") then
				local InstanceType = action:gsub("Class", "")
				Object = Instance.new(InstanceType)
				break
			end
		end

		if not Object then
			Object = Instance.new(child.Type)

			if child.RawType == "GROUP" then
				Object:Destroy()
				Object = Instance.new("Frame")
			end

			if child.Type == "ImageLabel" then
				if (child.RawType == "FRAME" or child.RawType == "GROUP") and Gui:GetAttribute("FigmaSetting_ImportFramesAsFrames") ~= false then
					Object:Destroy()
					Object = Instance.new("Frame")
				elseif child.IsText and Gui:GetAttribute("FigmaSetting_ImportTextAsText") ~= false then
					Object:Destroy()
					Object = Instance.new("TextLabel")
				end
			end
		end

		local CornerRadii = child.CornerRadii or Pure.CompileCornerRadii(nil, child.CornerRadius)
		local IsPlainFrame = Object.ClassName == "Frame"
		local HasUIShadow = UseUIShadows and not Pure.IsImageClass(Object) and Pure.HasMeaningfulShadow(child.Shadow)

		if RoundedFramesAsCanvasGroups and RespectCornerRadius and IsPlainFrame and Pure.HasCornerRadius(CornerRadii) then
			Object:Destroy()
			Object = Instance.new("CanvasGroup")
		end

		local IsClipped = ClipImportedFrames and not Actions.NoClip and (child.IsClipped or Object:IsA("ScrollingFrame"))
		local IsImageHost = Pure.IsImageClass(Object)
		local ShouldClip = IsClipped and not IsImageHost

		if IsClipped and IsImageHost then
			ClipImageChildren(child)
		end

		-- UIShadow draws outside the host rect; ClipsDescendants would hide offsets.
		-- (CanvasGroup still masks children; UIShadow on the group itself still renders.)
		if HasUIShadow then
			ShouldClip = false
		end

		child.Settings.ClipDescendants = ShouldClip
		Object.ClipsDescendants = ShouldClip

		local CanStyleAsFrame = Object:IsA("Frame") or Object:IsA("CanvasGroup")

		if CanStyleAsFrame and Gui:GetAttribute("FigmaSetting_RespectAutoImportFrameOpacity") then
			Object.BackgroundTransparency = 1 - child.Opacity
			Object.BorderSizePixel = 0
			Object.BackgroundColor3 = child.Color
		else
			Object.BackgroundTransparency = 1
		end

		Object.Parent = if child.ClipHost then CreateClipGroup(parent, child.ClipHost, child.LayoutOrder, RespectCornerRadius) else parent
		Object:SetAttribute("IsFigmaImportGroup", child.IsGroup)
		child.Name = Name

		-- Text first: a wide text shadow is shaped from the final text.
		ApplyImportedTextProperties(Object, child, Gui)
		Applicator.ApplyChangesFromData(Object, child)

		if Object:IsA("ScrollingFrame") then
			ApplyCanvasSize(Object, child)
		end

		ApplyImportEnhancements(Object, child, Gui)

		if Pure.HasCornerRadius(CornerRadii) and RespectCornerRadius then
			ApplyCornerRadii(Object, CornerRadii, if child.HasStroke then tonumber(child.Stroke) or 0 else 0, child.StrokeAlign)
		end

		if (Object:IsA("ImageLabel") or Object:IsA("ImageButton")) and Actions.Fit then
			Object.ScaleType = Enum.ScaleType.Fit
		end

		if not Actions.BreakAfter and child.Children and child.Children.Root then
			CreateRecursive(Object, child.Children, false)
		end
	end
end

function Creator.CreateFromData(selectedInstance : Instance, data : {[string] : any})
	CreateRecursive(selectedInstance, data, true)
end

return Creator
