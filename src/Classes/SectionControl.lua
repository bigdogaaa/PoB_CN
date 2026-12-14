-- Path of Building
--
-- Class: Section Control
-- Section box with label
--

---@class SectionControl: Control
local SectionClass = newClass("SectionControl", "Control")

function SectionClass:SectionControl(anchor, rect, label)
	self:Control(anchor, rect)
	self.label = label
	return self
end

function SectionClass:Draw()
	local x, y = self:GetPos()
	local width, height = self:GetSize()
	SetDrawLayer(nil, -10)
	SetDrawColor(0.66, 0.66, 0.66)
	DrawImage(nil, x, y, width, height)
	SetDrawColor(0.1, 0.1, 0.1)
	DrawImage(nil, x + 2, y + 2, width - 4, height - 4)
	SetDrawLayer(nil, 0)
	local label = self:GetProperty("label")
	local size = self.labelSize or 14
	local top = y - size / 2 + 1
	local labelWidth = DrawStringWidth(size, "VAR", label)
	SetDrawColor(0.66, 0.66, 0.66)
	DrawImage(nil, x + 6, top - 2, labelWidth + 6, size + 4)
	SetDrawColor(0, 0, 0)
	DrawImage(nil, x + 7, top - 1, labelWidth + 4, size + 2)
	SetDrawColor(1, 1, 1)
	DrawString(x + 9, top, "LEFT", size, "VAR", label)
end