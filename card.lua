-- From Area Extension by MajinBarx (MIT License, see LICENSE-AreaExtension.txt).
-- The "Outdoor Area" card on the game's Locations page (Company menu), below the Milestones card, in the look of
-- that card. UE4SS can't bind to a button's own click event, so a click is a left mouse press while the button is
-- under the mouse. The way of adding the card follows "The Office" by p0st21 (MIT License, see LICENSE-TheOffice.txt).
-- Card.new(prefix) makes one card; each card has its own prefix for the names of its widgets.
local Card = {}

local count = 0

-- Also false for an object that was destroyed: IsValid() still accepts those for up to a minute.
local function valid(o) return o ~= nil and DCT.valid(o) == true end

local function new(PREFIX, class, outer)
  count = count + 1
  -- Names must be unique within their outer, or the game can crash.
  local o = StaticConstructObject(StaticFindObject(class), outer, FName(string.format("%s%d_%d", PREFIX, os.time() % 100000, count)))
  if not valid(o) then error("could not create " .. class, 0) end
  return o
end

local function is(w, class)
  local ok, r = pcall(function() return w:IsA(StaticFindObject(class)) end)
  return ok and r == true
end

-- The first text with letters inside a widget: the title of the Milestones card.
local function first_text(w, depth)
  if depth > 8 or not valid(w) then return nil end
  if is(w, "/Script/UMG.TextBlock") then
    local ok, s = pcall(function() return w:GetText():ToString() end)
    if ok and s:match("%a%a%a") then return w end
    return nil
  end
  if not is(w, "/Script/UMG.PanelWidget") and not is(w, "/Script/UMG.ContentWidget") then
    local ok, root = pcall(function() return w.WidgetTree.RootWidget end)
    if ok and valid(root) then return first_text(root, depth + 1) end
    return nil
  end
  local ok, n = pcall(function() return w:GetChildrenCount() end)
  for i = 0, (ok and n or 0) - 1 do
    local found = first_text(w:GetChildAt(i), depth + 1)
    if found then return found end
  end
end

local function style_like(text, like, size)
  if not like then return end
  pcall(function() text:SetFont(like.Font) end)
  pcall(function() text:SetColorAndOpacity(like.ColorAndOpacity) end)
  if size then pcall(function() local f = text.Font; f.Size = size; text:SetFont(f) end) end
end

local function page()
  for _, p in ipairs(FindAllOf("DCTLocationsPageWidget") or {}) do
    if valid(p) and valid(p.MilestoneCard) then return p end
  end
end

local function build(self, p, title_text)
  local PREFIX = self.prefix
  local function new_(class, outer) return new(PREFIX, class, outer) end
  local milestones = p.MilestoneCard
  local column = milestones:GetParent()
  local outer = column:GetOuter()
  for i = column:GetChildrenCount() - 1, 0, -1 do                            -- an older card of ours
    local c = column:GetChildAt(i)
    if valid(c) and c:GetFName():ToString():find("^" .. PREFIX) then column:RemoveChild(c) end
  end
  local title_like = first_text(milestones, 0)
  local meta_like
  pcall(function() meta_like = p.MilestoneRows[1].MetaText end)
  if not valid(meta_like) then meta_like = nil end

  local root = new_("/Script/UMG.Border", outer)
  pcall(function() root:SetBrush(milestones.Background) end)
  pcall(function() root:SetBrushColor(milestones.BrushColor) end)
  pcall(function() root:SetPadding(milestones.Padding) end)
  local row = new_("/Script/UMG.HorizontalBox", outer)
  root:SetContent(row)

  local texts = new_("/Script/UMG.VerticalBox", outer)
  local title = new_("/Script/UMG.TextBlock", outer)
  style_like(title, title_like)
  title:SetText(FText(title_text))
  local meta = new_("/Script/UMG.TextBlock", outer)
  style_like(meta, meta_like or title_like, not meta_like and 13 or nil)
  pcall(function() meta:SetAutoWrapText(true) end)
  texts:AddChildToVerticalBox(title)
  local ms = texts:AddChildToVerticalBox(meta)
  pcall(function() ms:SetPadding({ Left = 0, Top = 4, Right = 0, Bottom = 0 }) end)
  local ts = row:AddChildToHorizontalBox(texts)
  pcall(function() ts:SetSize({ SizeRule = 1, Value = 1 }) end)              -- fill
  pcall(function() ts:SetVerticalAlignment(2) end)

  local button = nil
  pcall(function() button = new_("/Script/AITycoon.DCTStyledButton", outer); button:SetKind(0) end)
  if not valid(button) then button = new_("/Script/UMG.Border", outer) end    -- plain, but still clickable
  local label = new_("/Script/UMG.TextBlock", outer)
  style_like(label, title_like, 14)
  pcall(function() label:SetVisibility(3) end)                               -- the button gets the mouse
  local inner = button:SetContent(label)
  pcall(function() inner:SetPadding({ Left = 16, Top = 8, Right = 16, Bottom = 8 }); inner:SetHorizontalAlignment(2); inner:SetVerticalAlignment(2) end)
  local bs = row:AddChildToHorizontalBox(button)
  pcall(function() bs:SetPadding({ Left = 16, Top = 0, Right = 0, Bottom = 0 }); bs:SetVerticalAlignment(2) end)

  local slot = column:AddChildToVerticalBox(root)
  pcall(function() slot:SetPadding(milestones.Slot.Padding) end)
  self.w = { page = p, root = root, title = title, meta = meta, button = button, label = label, shown = {} }
  DCT.log("card added to the Locations page%s", title_like and "" or " (plain look)")
end

local Methods = {}

-- state: { title = text, meta = text, button = text or nil, enabled = bool }
function Methods:update(state)
  local p = page()
  if not p then return end
  local W = self.w
  if not W or W.page:GetAddress() ~= p:GetAddress() or not valid(W.root) then
    self.w = nil
    build(self, p, state.title)
    W = self.w
  end
  local s = W.shown
  if s.meta ~= state.meta then s.meta = state.meta; W.meta:SetText(FText(state.meta)) end
  if s.button ~= state.button then s.button = state.button; W.label:SetText(FText(state.button or "")) end
  local vis = state.button ~= nil
  if s.vis ~= vis then s.vis = vis; W.button:SetVisibility(vis and 0 or 1) end
  if s.enabled ~= state.enabled then
    s.enabled = state.enabled
    pcall(function() W.button:SetIsEnabled(state.enabled) end)
    pcall(function() W.label:SetRenderOpacity(state.enabled and 1 or 0.45) end)
  end
end

-- True if the button is under the mouse, shown and enabled.
function Methods:button_hovered()
  local W = self.w
  if not W or not valid(W.button) or not W.shown.vis or not W.shown.enabled then return false end
  local ok, r = pcall(function() return W.root:IsVisible() and W.button:IsHovered() end)
  return ok and r == true
end

-- Forget the widgets, untouched (another world was loaded).
function Methods:reset() self.w = nil end

function Card.new(prefix) return setmetatable({ prefix = prefix }, { __index = Methods }) end

return Card
