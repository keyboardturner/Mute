local addonName, Mute = ...;
local L = Mute.L;

local ICON_ATLAS = "voicechat-icon-speaker-mute";
local ICON_SIZE = 14;
local ICON_SPACING = 2;

local function IsMutedName(name)
	if issecretvalue(name) or type(name) ~= "string" or name == "" then return false; end
	return Mute.Muter:IsMuted(name) and true or false;
end

-- returns the names of the muted players in a listing
local function GetMutedNames(resultID, info)
	local names, seen = {}, {};
	local function Check(name)
		if not IsMutedName(name) then return; end
		local key = Mute.CanonicalName(name);
		if not seen[key] then
			seen[key] = true;
			names[#names + 1] = name;
		end
	end

	Check(info.leaderName);

	local numMembers = info.numMembers;
	if not issecretvalue(numMembers) then
		for i = 1, numMembers do
			local player = C_LFGList.GetSearchResultPlayerInfo(resultID, i);
			if player and not issecretvalue(player) then
				Check(player.name);
			end
		end
	end
	return names;
end

-- the icon goes after whatever is last on the name line
local function GetAnchor(row, isSolo)
	if row.NewPlayerFriendlyIcon:IsShown() then
		return row.NewPlayerFriendlyIcon;
	end
	if isSolo and row.ClassIcon:IsShown() then
		return row.ClassIcon;
	end
	if row.DiscordIcon and row.DiscordIcon:IsShown() then
		return row.DiscordIcon;
	end
	return row.Name;
end

local function FitName(row, reserved)
	local maxWidth = row.NameMaxWidth - reserved;
	if row.DiscordIcon and row.DiscordIcon:IsShown() then
		maxWidth = maxWidth - row.DiscordIcon:GetWidth() - 4;
	end
	if row.NewPlayerFriendlyIcon:IsShown() then
		maxWidth = maxWidth - row.NewPlayerFriendlyIcon:GetWidth() - 1;
	end
	row.Name:SetWidth(0);
	if row.Name:GetWidth() > maxWidth then
		row.Name:SetWidth(maxWidth);
	end
end

local function UpdateRow(row)
	if not row or not row.resultID or not row.Name then return; end

	local wasShown = row.MuteIcon and row.MuteIcon:IsShown();
	if row.MuteIcon then row.MuteIcon:Hide(); end

	local info = C_LFGList.GetSearchResultInfo(row.resultID);
	if not info then return; end

	local hasSelf = info.hasSelf;
	if (not issecretvalue(hasSelf) and hasSelf) or #GetMutedNames(row.resultID, info) == 0 then
		if wasShown then FitName(row, 0); end
		return;
	end

	local icon = row.MuteIcon;
	if not icon then
		icon = row:CreateTexture(nil, "OVERLAY");
		icon:SetAtlas(ICON_ATLAS);
		icon:SetSize(ICON_SIZE, ICON_SIZE);
		row.MuteIcon = icon;
	end

	FitName(row, ICON_SIZE + ICON_SPACING);

	local numMembers, isDelisted = info.numMembers, info.isDelisted;
	local isSolo = not issecretvalue(numMembers) and numMembers == 1;
	icon:ClearAllPoints();
	icon:SetPoint("LEFT", GetAnchor(row, isSolo), "RIGHT", ICON_SPACING, 0);
	icon:SetDesaturated(not issecretvalue(isDelisted) and isDelisted or false);
	icon:Show();
end

local function CreateIcon(parent)
	local icon = parent:CreateTexture(nil, "OVERLAY");
	icon:SetAtlas(ICON_ATLAS);
	icon:SetSize(ICON_SIZE, ICON_SIZE);
	return icon;
end

-- adds the icon to a member line in the tooltip
local function UpdateMemberLine(line)
	if line.MuteIcon then line.MuteIcon:Hide(); end
	if not line:IsShown() or not IsMutedName(line.Name:GetText()) then return 0; end

	local icon = line.MuteIcon;
	if not icon then
		icon = CreateIcon(line);
		line.MuteIcon = icon;
	end

	local anchor = line.Level;
	local width = line.Name:GetWidth() + 4 + line.Level:GetWidth() + 4;
	for _, role in ipairs(line.Roles) do
		if role:IsShown() then
			anchor = role;
			width = width + role:GetWidth();
		end
	end

	icon:ClearAllPoints();
	icon:SetPoint("LEFT", anchor, "RIGHT", ICON_SPACING, 0);
	icon:Show();
	return width + ICON_SPACING + ICON_SIZE;
end

local function UpdateTooltip(tooltip, resultID)
	if tooltip.MuteText then tooltip.MuteText:Hide(); end

	local lineWidth = UpdateMemberLine(tooltip.Leader);
	for line in tooltip.memberPool:EnumerateActive() do
		lineWidth = math.max(lineWidth, UpdateMemberLine(line));
	end

	local info = C_LFGList.GetSearchResultInfo(resultID);
	if not info then return; end
	local hasSelf = info.hasSelf;
	if not issecretvalue(hasSelf) and hasSelf then return; end

	if lineWidth > 0 then
		local leftPadding = 11 + (tooltip.LeaderIcon:IsShown() and tooltip.LeaderIcon:GetWidth() or 0);
		tooltip:SetWidth(math.max(tooltip:GetWidth(), leftPadding + lineWidth + 11));
	end

	local names = GetMutedNames(resultID, info);
	if #names == 0 then return; end

	local text = tooltip.MuteText;
	if not text then
		text = tooltip:CreateFontString(nil, "ARTWORK", "GameFontRed");
		text:SetJustifyH("LEFT");
		text:SetWordWrap(true);
		text:SetPoint("BOTTOMLEFT", tooltip, "BOTTOMLEFT", 11, 10);
		tooltip.MuteText = text;
	end

	text:SetWidth(tooltip:GetWidth() - 22);
	text:SetText(string.format(L["MutedPlayers_Header"], #names) .. ": " .. table.concat(names, ", "));
	text:Show();
	tooltip:SetHeight(tooltip:GetHeight() + text:GetStringHeight() + 8);
end

-- who list
local function AddWhoTooltipLine(row)
	if not row.MuteName then return; end
	if GameTooltip:GetOwner() ~= row or not GameTooltip:IsShown() then
		GameTooltip:SetOwner(row, "ANCHOR_LEFT");
		GameTooltip:SetText(row.MuteName);
	end
	GameTooltip:AddLine(L["PlayerIsMuted"], RED_FONT_COLOR.r, RED_FONT_COLOR.g, RED_FONT_COLOR.b);
	GameTooltip:Show();
end

local function UpdateWhoRow(row, elementData)
	if row.MuteIcon then row.MuteIcon:Hide(); end
	row.MuteName = nil;

	local name = elementData and elementData.info and elementData.info.fullName;
	if not IsMutedName(name) then return; end
	row.MuteName = name;

	if not row.MuteIcon then
		row.MuteIcon = CreateIcon(row);
		row:HookScript("OnEnter", AddWhoTooltipLine);
	end

	row.MuteIcon:ClearAllPoints();
	row.MuteIcon:SetPoint("LEFT", row.Name, "LEFT", row.Name:GetStringWidth() + ICON_SPACING, 0);
	row.MuteIcon:Show();
end

local rowHooked, tooltipHooked, whoHooked = false, false, false;
local function TryHook()
	if not rowHooked and type(LFGBrowseSearchEntry_Update) == "function" then
		hooksecurefunc("LFGBrowseSearchEntry_Update", UpdateRow);
		rowHooked = true;
	end
	if not tooltipHooked and type(LFGBrowseSearchEntryTooltip_UpdateAndShow) == "function" then
		hooksecurefunc("LFGBrowseSearchEntryTooltip_UpdateAndShow", UpdateTooltip);
		tooltipHooked = true;
	end

	if not whoHooked and LFGWhoListFrame then
		LFGWhoListFrame.ScrollBox:RegisterCallback(ScrollBoxListMixin.Event.OnInitializedFrame, function(_, row, elementData)
			UpdateWhoRow(row, elementData);
		end, Mute);
		LFGWhoListFrame.ScrollBox:ForEachFrame(UpdateWhoRow);
		whoHooked = true;
	end
end

-- update visible rows when someone is muted or unmuted
local refreshQueued = false;
hooksecurefunc(Mute, "OnMuteListChanged", function()
	if refreshQueued then return; end
	refreshQueued = true;
	RunNextFrame(function()
		refreshQueued = false;
		if rowHooked and LFGBrowseFrame and LFGBrowseFrame:IsVisible() then
			LFGBrowseFrame.ScrollBox:ForEachFrame(UpdateRow);
		end
		if whoHooked then
			LFGWhoListFrame.ScrollBox:ForEachFrame(UpdateWhoRow);
		end
	end);
end);

local function funkyfunc()
	TryHook();
end

EventUtil.ContinueOnAddOnLoaded("Blizzard_GroupFinder_VanillaStyle", funkyfunc);