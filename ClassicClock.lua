-- ClassicClock.lua
-- Native 1.12.1 clock/alarm implementation, no XML.
-- All frame construction is deferred to VARIABLES_LOADED so that
-- base UI templates (UIDropDownMenuTemplate, InputBoxTemplate, etc.)
-- and parent frames (MinimapBackdrop) are guaranteed to exist.

-- ClassicAPI too old (see classicapi_check.lua): define nothing, not even /alarm.
if CLASSICCLOCK_CLASSICAPI_MISSING then return end

local floor                 = floor;
local min                    = min;
local max                    = max;
local tonumber               = tonumber;
local gsub                   = gsub;
local format                 = format;
local date                   = date;
local GetGameTime            = GetGameTime;

local WARNING_MINUTES_BEFORE = 2;

-------------------------------------------------------------------------------
-- Settings
-------------------------------------------------------------------------------

local Settings               = {
	militaryTime = false,
	localTime    = false,
	alarmHour    = 12,
	alarmMinute  = 0,
	alarmAM      = true,
	alarmMessage = "",
	alarmEnabled = false,
	showClockButton = true,
	alarmMaster     = true,
	tooltipExtras   = true,
};

local SAVED_VARS_DEFAULTS    = {
	militaryTime = false,
	localTime    = false,
	alarmTime    = 12 * 60,
	alarmMessage = "",
	alarmEnabled = false,
	showClockButton = true,   -- minimap clock button
	alarmMaster     = true,   -- alarm and countdown sounds on the Master channel
	tooltipExtras   = true,   -- realm date and daily reset in the clock tooltip
};

-- Sound channel for the alarm, warning and countdown-finished sounds (also used by
-- Stopwatch.lua). "Master" lets them be heard with sound effects muted.
function ClassicClock_SoundChannel()
	if Settings.alarmMaster then return "Master"; end
	return "SFX";
end

-------------------------------------------------------------------------------
-- Slash command  (defined early so /alarm works even if UI build fails)
-------------------------------------------------------------------------------

SLASH_ALARM1                 = "/alarm";
SlashCmdList["ALARM"]        = function() ClassicClock_Toggle(); end;

-------------------------------------------------------------------------------
-- GameTime helpers
-- Local on purpose: the stock FrameXML has its own global GameTime_GetTime()
-- that other addons (e.g. DPSMate) call, and must not be replaced by ours.
-------------------------------------------------------------------------------

local function GameTime_ComputeMinutes(hour, minute, militaryTime, isAM)
	local h = hour;
	if not militaryTime then
		if isAM then
			if h == 12 then h = 0; end
		else
			if h ~= 12 then h = h + 12; end
		end
	end
	return h * 60 + minute;
end

local function GameTime_ComputeStandardTime(militaryHour)
	if militaryHour == 0 then
		return 12, true;
	elseif militaryHour < 12 then
		return militaryHour, true;
	elseif militaryHour == 12 then
		return 12, false;
	else
		return militaryHour - 12, false;
	end
end

local function GameTime_ComputeMilitaryTime(hour, isAM)
	if isAM then
		if hour == 12 then return 0; end
		return hour;
	else
		if hour == 12 then return 12; end
		return hour + 12;
	end
end

local function GameTime_GetTime(useLocalTime)
	local hour, minute;
	if useLocalTime then
		hour   = tonumber(date("%H"));
		minute = tonumber(date("%M"));
	else
		hour, minute = GetGameTime();
	end
	if Settings.militaryTime then
		return format(CLASSICCLOCK_24HOUR_TOOLTIP, hour, minute);
	end
	local isAM = (hour < 12);
	if hour == 0 then
		hour = 12;
	elseif hour > 12 then
		hour = hour - 12;
	end
	if isAM then
		return format(TIME_TWELVEHOURAM, hour, minute);
	else
		return format(TIME_TWELVEHOURPM, hour, minute);
	end
end

local function GameTime_UpdateTooltip()
	local gh, gm = GetGameTime();
	local lh     = tonumber(date("%H"));
	local lm     = tonumber(date("%M"));
	local function Fmt(h, m)
		if Settings.militaryTime then return format(CLASSICCLOCK_24HOUR_TOOLTIP, h, m); end
		local am = (h < 12);
		if h == 0 then h = 12; elseif h > 12 then h = h - 12; end
		if am then
			return format(TIME_TWELVEHOURAM, h, m);
		else
			return format(TIME_TWELVEHOURPM, h, m);
		end
	end
	GameTooltip:AddDoubleLine(GAMETIME_TOOLTIP_GAME_TIME, Fmt(gh, gm));
	if Settings.localTime then
		GameTooltip:AddDoubleLine(GAMETIME_TOOLTIP_LOCAL_TIME, Fmt(lh, lm));
	end
	if Settings.tooltipExtras then
		-- ClassicAPI C_DateAndTime: realm wall-clock date, and seconds to the daily
		-- reset (midnight UTC; a realm may shift it). Both return nothing before login.
		local d = C_DateAndTime.GetCurrentCalendarTime();
		if d and d.year then
			GameTooltip:AddDoubleLine(GAMETIME_TOOLTIP_REALM_DATE, format("%s %d %s %d",
				CLASSICCLOCK_WEEKDAYS[d.weekday] or "", d.monthDay,
				CLASSICCLOCK_MONTHS[d.month] or "", d.year));
		end
		local secs = C_DateAndTime.GetSecondsUntilDailyReset();
		if secs then
			GameTooltip:AddDoubleLine(GAMETIME_TOOLTIP_DAILY_RESET,
				format(CLASSICCLOCK_RESET_FORMAT, floor(secs / 3600), floor(math.mod(secs, 3600) / 60)));
		end
	end
end

-------------------------------------------------------------------------------
-- Private helpers
-------------------------------------------------------------------------------

local function _GetCurrentMinutes()
	local h, m;
	if Settings.localTime then
		local d = date("*t"); h, m = d.hour, d.min;
	else
		h, m = GetGameTime();
	end
	return m + h * 60;
end

local function _GetAlarmMinutes()
	return GameTime_ComputeMinutes(Settings.alarmHour, Settings.alarmMinute,
		Settings.militaryTime, Settings.alarmAM);
end

local function _Setting_Set(field, value)
	Settings[field] = value;
	if ClassicClockSavedVars then ClassicClockSavedVars[field] = value; end
end

local function _Setting_SetTime()
	local t = GameTime_ComputeMinutes(Settings.alarmHour, Settings.alarmMinute,
		Settings.militaryTime, Settings.alarmAM);
	if ClassicClockSavedVars then ClassicClockSavedVars.alarmTime = t; end
end

-------------------------------------------------------------------------------
-- Forward declarations for frame locals (set during VARIABLES_LOADED)
-------------------------------------------------------------------------------

local tm, tmTicker;
local swCheck;
local hourDropdown, minuteDropdown, ampmDropdown;
local alarmMsgEdit, alarmEnabledBtn, militaryCheck, localTimeCheck;
local clockBtn, clockTicker, alarmFiredTex;

-------------------------------------------------------------------------------
-- Setting appliers shared by the clock panel and the AddOn Options page
-------------------------------------------------------------------------------

local function _SetLocalTime(value)
	_Setting_Set("localTime", value and true or false);
	ClassicClock_StartCheckingAlarm();
	local newText = GameTime_GetTime(Settings.localTime);
	if tmTicker then tmTicker:SetText(newText); end
	if clockTicker then clockTicker:SetText(newText); end
	if localTimeCheck then localTimeCheck:SetChecked(Settings.localTime); end
end

local function _SetMilitaryTime(value)
	if (value and true or false) ~= Settings.militaryTime then
		ClassicClock_ToggleTimeFormat();
	end
	if militaryCheck then militaryCheck:SetChecked(Settings.militaryTime); end
end

local function _SetShowClockButton(value)
	_Setting_Set("showClockButton", value and true or false);
	if not clockBtn then return; end
	-- A firing alarm keeps the button up; TurnOffAlarm hides it again via prevShown.
	if clockBtn.alarmFiring then
		clockBtn.prevShown = Settings.showClockButton;
	elseif Settings.showClockButton then
		clockBtn:Show();
	else
		clockBtn:Hide();
	end
end

-------------------------------------------------------------------------------
-- Public API  (safe to call after VARIABLES_LOADED)
-------------------------------------------------------------------------------

function ClassicClock_Toggle()
	if tm and tm:IsShown() then
		tm:Hide();
	elseif tm then
		tm:Show();
	end
end

function ClassicClock_Update()
	if not tm then return; end
	tmTicker:SetText(GameTime_GetTime(Settings.localTime));
	ClassicClock_UpdateAlarmTime();
	alarmMsgEdit:SetText(Settings.alarmMessage);
	alarmEnabledBtn:SetChecked(Settings.alarmEnabled);
	militaryCheck:SetChecked(Settings.militaryTime);
	localTimeCheck:SetChecked(Settings.localTime);
end

function ClassicClock_UpdateAlarmTime()
	if not hourDropdown then return; end
	local function SetupHour()
		local hMin, hMax = Settings.militaryTime and 0 or 1, Settings.militaryTime and 23 or 12;
		UIDropDownMenu_SetWidth(38, hourDropdown);
		UIDropDownMenu_Initialize(hourDropdown, function()
			for h = hMin, hMax do
				local hour   = h;
				local info   = UIDropDownMenu_CreateInfo();
				info.text    = Settings.militaryTime and format(CLASSICCLOCK_24HOUR, hour) or tostring(hour);
				info.value   = hour;
				info.checked = (Settings.alarmHour == hour);
				info.func    = function()
					local old = Settings.alarmHour;
					Settings.alarmHour = hour;
					if hour ~= old then ClassicClock_StartCheckingAlarm(); end
					_Setting_SetTime();
					UIDropDownMenu_SetSelectedValue(hourDropdown, hour);
				end;
				UIDropDownMenu_AddButton(info);
			end
		end);
		UIDropDownMenu_SetSelectedValue(hourDropdown, Settings.alarmHour);
	end
	local function SetupMinute()
		UIDropDownMenu_SetWidth(38, minuteDropdown);
		UIDropDownMenu_Initialize(minuteDropdown, function()
			for m = 0, 55, 5 do
				local minute = m;
				local info   = UIDropDownMenu_CreateInfo();
				info.text    = format(CLASSICCLOCK_24HOUR, minute);
				info.value   = minute;
				info.checked = (Settings.alarmMinute == minute);
				info.func    = function()
					local old = Settings.alarmMinute;
					Settings.alarmMinute = minute;
					if minute ~= old then ClassicClock_StartCheckingAlarm(); end
					_Setting_SetTime();
					UIDropDownMenu_SetSelectedValue(minuteDropdown, minute);
				end;
				UIDropDownMenu_AddButton(info);
			end
		end);
		UIDropDownMenu_SetSelectedValue(minuteDropdown, Settings.alarmMinute);
	end
	local function SetupAMPM()
		UIDropDownMenu_SetWidth(38, ampmDropdown);
		UIDropDownMenu_Initialize(ampmDropdown, function()
			local info;
			info         = UIDropDownMenu_CreateInfo();
			info.text    = CLASSICCLOCK_AM;
			info.value   = true;
			info.checked = (Settings.alarmAM == true);
			info.func    = function()
				Settings.alarmAM = true;
				ClassicClock_StartCheckingAlarm();
				_Setting_SetTime();
				UIDropDownMenu_SetSelectedValue(ampmDropdown, true);
			end;
			UIDropDownMenu_AddButton(info);
			info         = UIDropDownMenu_CreateInfo();
			info.text    = CLASSICCLOCK_PM;
			info.value   = false;
			info.checked = (Settings.alarmAM == false);
			info.func    = function()
				Settings.alarmAM = false;
				ClassicClock_StartCheckingAlarm();
				_Setting_SetTime();
				UIDropDownMenu_SetSelectedValue(ampmDropdown, false);
			end;
			UIDropDownMenu_AddButton(info);
		end);
		UIDropDownMenu_SetSelectedValue(ampmDropdown, Settings.alarmAM);
	end
	SetupHour(); SetupMinute(); SetupAMPM();
	if Settings.militaryTime then ampmDropdown:Hide(); else ampmDropdown:Show(); end
end

function ClassicClock_ToggleTimeFormat()
	if Settings.militaryTime then
		_Setting_Set("militaryTime", false);
		Settings.alarmHour, Settings.alarmAM = GameTime_ComputeStandardTime(Settings.alarmHour);
	else
		_Setting_Set("militaryTime", true);
		Settings.alarmHour = GameTime_ComputeMilitaryTime(Settings.alarmHour, Settings.alarmAM);
	end
	_Setting_SetTime();
	ClassicClock_UpdateAlarmTime();
	if tmTicker then tmTicker:SetText(GameTime_GetTime(Settings.localTime)); end
	if clockTicker then clockTicker:SetText(GameTime_GetTime(Settings.localTime)); end
end

function ClassicClock_StartCheckingAlarm()
	if not clockBtn then return; end
	clockBtn.checkAlarm = true;
	local alarmTime     = GameTime_ComputeMinutes(Settings.alarmHour, Settings.alarmMinute,
		Settings.militaryTime, Settings.alarmAM);
	local warnTime      = alarmTime - WARNING_MINUTES_BEFORE;
	if warnTime < 0 then warnTime = warnTime + 1440; end
	clockBtn.warningTime       = warnTime;
	clockBtn.checkAlarmWarning = true;
end

function ClassicClock_CheckAlarm()
	local currTime  = _GetCurrentMinutes();
	local alarmTime = GameTime_ComputeMinutes(Settings.alarmHour, Settings.alarmMinute,
		Settings.militaryTime, Settings.alarmAM);
	if clockBtn.checkAlarmWarning and currTime == clockBtn.warningTime then
		clockBtn.checkAlarmWarning = false;
		-- "Master": an alarm must be heard even with sound effects muted.
		PlaySoundFile("Interface\\AddOns\\ClassicClock\\Sounds\\alarmclockwarning1.ogg", ClassicClock_SoundChannel());
	end
	if currTime == alarmTime then
		ClassicClock_FireAlarm();
	end
end

function ClassicClock_FireAlarm()
	clockBtn.alarmFiring = true;
	clockBtn.checkAlarm  = false;
	if gsub(Settings.alarmMessage, "%s", "") ~= "" then
		local info = ChatTypeInfo["SYSTEM"];
		DEFAULT_CHAT_FRAME:AddMessage(Settings.alarmMessage, info.r, info.g, info.b, info.id);
		local warnInfo = ChatTypeInfo["RAID_WARNING"];
		RaidWarningFrame:AddMessage(Settings.alarmMessage, warnInfo.r, warnInfo.g, warnInfo.b, 1.0);
	end
	PlaySoundFile("Interface\\AddOns\\ClassicClock\\Sounds\\alarmclockwarning2.ogg", ClassicClock_SoundChannel());
	alarmFiredTex:Show();
	clockBtn.prevShown = clockBtn:IsShown();
	clockBtn:Show();
end

function ClassicClock_TurnOffAlarm()
	if not clockBtn then return; end
	if alarmFiredTex then alarmFiredTex:Hide(); end
	if not clockBtn.prevShown then clockBtn:Hide(); end
	clockBtn.alarmFiring = false;
end

function ClassicClock_IsAlarmFiring()
	return clockBtn and clockBtn.alarmFiring;
end

-------------------------------------------------------------------------------
-- AddOn Options page (Game Menu > AddOn Options > Classic Clock)
-- Built with ClassicAPIOptionsKit. The clock panel keeps its own controls;
-- both go through the same appliers, so they stay in step.
-------------------------------------------------------------------------------

local optionsPage;

local function _Option(key, default, apply)
	return {
		get   = function() return Settings[key]; end,
		set   = function(value) apply(value); end,
		reset = function() apply(default); end,
	};
end

local function BuildOptions()
	local Kit  = ClassicAPIOptionsKit;
	local page = Kit:NewPage({name = "Classic Clock", subtitle = CLASSICCLOCK_OPT_SUBTITLE});

	page:Header(CLASSICCLOCK_OPT_HEADER_CLOCK);
	page:Checkbox({label = CLASSICCLOCK_OPT_SHOW_BUTTON, tooltip = CLASSICCLOCK_OPT_SHOW_BUTTON_TIP,
		searchTags = "minimap",
		setting = _Option("showClockButton", true, _SetShowClockButton)});
	page:Checkbox({label = CLASSICCLOCK_24HOURMODE, tooltip = CLASSICCLOCK_OPT_24HOUR_TIP,
		setting = _Option("militaryTime", false, _SetMilitaryTime)});
	page:Checkbox({label = CLASSICCLOCK_OPT_LOCALTIME, tooltip = CLASSICCLOCK_OPT_LOCALTIME_TIP,
		setting = _Option("localTime", false, _SetLocalTime)});
	page:Checkbox({label = CLASSICCLOCK_OPT_TOOLTIP_EXTRAS, tooltip = CLASSICCLOCK_OPT_TOOLTIP_EXTRAS_TIP,
		searchTags = "reset date",
		setting = _Option("tooltipExtras", true, function(v)
			_Setting_Set("tooltipExtras", v and true or false);
		end)});

	page:Header(CLASSICCLOCK_OPT_HEADER_SOUND);
	page:Checkbox({label = CLASSICCLOCK_OPT_MASTER, tooltip = CLASSICCLOCK_OPT_MASTER_TIP,
		searchTags = "alarm sound volume",
		setting = _Option("alarmMaster", true, function(v)
			_Setting_Set("alarmMaster", v and true or false);
		end)});

	page:Header(STOPWATCH_TITLE);
	page:Button({label = CLASSICCLOCK_OPT_RESET_SW, onClick = function() Stopwatch_ResetPosition(); end});
	page:Text(CLASSICCLOCK_OPT_SLASH_HELP);

	optionsPage = page;
end

-------------------------------------------------------------------------------
-- Deferred frame construction + SavedVars init
-------------------------------------------------------------------------------

local bootstrap = CreateFrame("Frame");
bootstrap:RegisterEvent("VARIABLES_LOADED");
bootstrap:SetScript("OnEvent", function()
	-- SavedVars init
	if not ClassicClockSavedVars then ClassicClockSavedVars = {}; end
	for k, v in pairs(SAVED_VARS_DEFAULTS) do
		if ClassicClockSavedVars[k] == nil then ClassicClockSavedVars[k] = v; end
	end
	Settings.militaryTime = ClassicClockSavedVars.militaryTime;
	Settings.localTime    = ClassicClockSavedVars.localTime;
	Settings.alarmMessage = ClassicClockSavedVars.alarmMessage;
	Settings.alarmEnabled = ClassicClockSavedVars.alarmEnabled;
	Settings.showClockButton = ClassicClockSavedVars.showClockButton;
	Settings.alarmMaster     = ClassicClockSavedVars.alarmMaster;
	Settings.tooltipExtras   = ClassicClockSavedVars.tooltipExtras;

	local alarmTime       = tonumber(ClassicClockSavedVars.alarmTime) or SAVED_VARS_DEFAULTS.alarmTime;
	Settings.alarmHour    = floor(alarmTime / 60);
	Settings.alarmMinute  = max(min(alarmTime - Settings.alarmHour * 60, 59), 0);
	Settings.alarmHour    = max(min(Settings.alarmHour, 23), 0);
	if not Settings.militaryTime then
		if Settings.alarmHour == 0 then
			Settings.alarmHour = 12; Settings.alarmAM = true;
		elseif Settings.alarmHour < 12 then
			Settings.alarmAM = true;
		elseif Settings.alarmHour == 12 then
			Settings.alarmAM = false;
		else
			Settings.alarmHour = Settings.alarmHour - 12; Settings.alarmAM = false;
		end
	end

	-- PLAYER_LOGOUT handled on the main frame once it exists
	bootstrap:UnregisterEvent("VARIABLES_LOADED");

	---------------------------------------------------------------------------
	-- ClassicClockFrame
	---------------------------------------------------------------------------

	tm = CreateFrame("Frame", "ClassicClockFrame", UIParent);
	tm:SetWidth(256);
	tm:SetHeight(256);
	tm:SetPoint("TOPLEFT", Minimap, "BOTTOMLEFT", 0, -10);
	tm:SetToplevel(true);
	tm:EnableMouse(true);
	tm:SetMovable(true);
	tm:SetFrameStrata("DIALOG");
	tm:Hide();

	-- LootFrame-style panel: single texture fills the entire frame
	local panel = tm:CreateTexture(nil, "ARTWORK");
	panel:SetTexture("Interface\\LootFrame\\UI-LootPanel");
	panel:SetAllPoints(tm);

	-- Globe replaces the portrait slot (LootFrame portrait is TOPLEFT 10,-8, 58x58)
	local globe = tm:CreateTexture(nil, "OVERLAY");
	globe:SetTexture("Interface\\AddOns\\ClassicClock\\Textures\\globeicon");
	globe:SetWidth(58); globe:SetHeight(58);
	globe:SetPoint("TOPLEFT", tm, "TOPLEFT", 10, -8);

	-- Clock ticker over the globe
	tmTicker = tm:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge");
	-- zhCN/zhTW fonts sit differently; localization.lua sets the override
	tmTicker:SetPoint("CENTER", globe, "CENTER", 0, CLOCK_TICKER_Y_OVERRIDE or 0);
	tmTicker:SetJustifyH("CENTER");

	-- Title to the right of the portrait, matching LootFrame's "ITEMS" label position
	local tmTitle = tm:CreateFontString(nil, "OVERLAY", "GameFontNormal");
	tmTitle:SetPoint("CENTER", tm, "CENTER", -12, 102);
	tmTitle:SetText(CLASSICCLOCK_TITLE);

	-- Close button matching LootFrame's minimize button placement
	local tmClose = CreateFrame("Button", "ClassicClockCloseButton", tm);
	tmClose:SetWidth(32); tmClose:SetHeight(32);
	tmClose:SetPoint("CENTER", tm, "TOPRIGHT", -81, -26);
	tmClose:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up");
	tmClose:SetPushedTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Down");
	tmClose:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight");
	tmClose:GetHighlightTexture():SetBlendMode("ADD");
	tmClose:SetScript("OnClick", function() tm:Hide(); end);

	-- All content sits in the panel's usable area: left=24, top=-80, usable width=162px
	-- (right 70px of the 256px panel is decorative border per LootFrame HitRectInsets)
	local CONTENT_LEFT  = 24;
	local CONTENT_TOP   = -80;
	local CONTENT_WIDTH = 162;

	-- Stopwatch row: label on the left, pocket watch check button on the right
	local swRow         = CreateFrame("Frame", "ClassicClockStopwatchFrame", tm);
	swRow:SetWidth(CONTENT_WIDTH); swRow:SetHeight(28);
	swRow:SetPoint("TOPLEFT", tm, "TOPLEFT", CONTENT_LEFT, CONTENT_TOP);

	swCheck = CreateFrame("CheckButton", "ClassicClockStopwatchCheck", swRow);
	swCheck:SetWidth(28); swCheck:SetHeight(28);
	swCheck:SetPoint("RIGHT", swRow, "RIGHT", -5, 40);
	swCheck:SetNormalTexture("Interface\\Icons\\INV_Misc_PocketWatch_01");
	swCheck:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square");
	swCheck:GetHighlightTexture():SetBlendMode("ADD");
	swCheck:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight");
	swCheck:GetCheckedTexture():SetBlendMode("ADD");
	swCheck:SetScript("OnClick", function()
		Stopwatch_Toggle();
		if swCheck:GetChecked() then
			PlaySound("igMainMenuOptionCheckBoxOn");
		else
			PlaySound("igMainMenuQuit");
		end
	end);

	local swLabel = swRow:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall");
	swLabel:SetPoint("LEFT", swRow, "LEFT", 50, 40);
	swLabel:SetPoint("RIGHT", swCheck, "LEFT", 46, 40);
	swLabel:SetJustifyH("LEFT");
	swLabel:SetText(CLASSICCLOCK_SHOW_STOPWATCH);

	-- Alarm time label + dropdowns, anchored to top of usable content area
	local alarmTimeFrame = CreateFrame("Frame", "ClassicClockAlarmTimeFrame", tm);
	alarmTimeFrame:SetWidth(CONTENT_WIDTH); alarmTimeFrame:SetHeight(46);
	alarmTimeFrame:SetPoint("TOPLEFT", tm, "TOPLEFT", CONTENT_LEFT, CONTENT_TOP);

	local alarmTimeLabel = alarmTimeFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall");
	alarmTimeLabel:SetPoint("TOPLEFT", alarmTimeFrame, "TOPLEFT", 0, 0);
	alarmTimeLabel:SetText(CLASSICCLOCK_ALARM_TIME);

	hourDropdown = CreateFrame("Frame", "ClassicClockAlarmTimeFrameHourDropdown",
		alarmTimeFrame, "UIDropDownMenuTemplate");
	hourDropdown:SetPoint("TOPLEFT", alarmTimeLabel, "BOTTOMLEFT", -15, -4);

	minuteDropdown = CreateFrame("Frame", "ClassicClockAlarmTimeFrameMinuteDropdown",
		alarmTimeFrame, "UIDropDownMenuTemplate");
	minuteDropdown:SetPoint("LEFT", hourDropdown, "RIGHT", -34, 0);

	ampmDropdown = CreateFrame("Frame", "ClassicClockAlarmTimeFrameAMPMDropdown",
		alarmTimeFrame, "UIDropDownMenuTemplate");
	ampmDropdown:SetPoint("LEFT", minuteDropdown, "RIGHT", -29, 0);

	-- Alarm message label + editbox, chained below the dropdowns
	local alarmMsgFrame = CreateFrame("Frame", "ClassicClockAlarmMessageFrame", tm);
	alarmMsgFrame:SetWidth(CONTENT_WIDTH); alarmMsgFrame:SetHeight(36);
	alarmMsgFrame:SetPoint("TOPLEFT", alarmTimeFrame, "BOTTOMLEFT", 0, -4);

	local alarmMsgLabel = alarmMsgFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall");
	alarmMsgLabel:SetPoint("TOPLEFT", alarmMsgFrame, "TOPLEFT", 0, 0);
	alarmMsgLabel:SetText(CLASSICCLOCK_ALARM_MESSAGE);

	alarmMsgEdit = CreateFrame("EditBox", "ClassicClockAlarmMessageEditBox",
		alarmMsgFrame, "InputBoxTemplate");
	alarmMsgEdit:SetWidth(CONTENT_WIDTH - 4); alarmMsgEdit:SetHeight(20);
	alarmMsgEdit:SetPoint("TOPLEFT", alarmMsgLabel, "BOTTOMLEFT", 4, -2);
	alarmMsgEdit:SetAutoFocus(false);
	alarmMsgEdit:SetMaxLetters(32);
	alarmMsgEdit:SetScript("OnEnterPressed", function() alarmMsgEdit:ClearFocus(); end);
	alarmMsgEdit:SetScript("OnEscapePressed", function() alarmMsgEdit:ClearFocus(); end);
	alarmMsgEdit:SetScript("OnEditFocusLost", function()
		_Setting_Set("alarmMessage", alarmMsgEdit:GetText());
	end);

	-- Enable alarm checkbox, chained below the message editbox
	alarmEnabledBtn = CreateFrame("CheckButton", "ClassicClockAlarmEnabledButton",
		tm, "UICheckButtonTemplate");
	alarmEnabledBtn:SetWidth(24); alarmEnabledBtn:SetHeight(24);
	alarmEnabledBtn:SetPoint("TOPLEFT", alarmMsgFrame, "BOTTOMLEFT", 0, -1);
	getglobal(alarmEnabledBtn:GetName() .. "Text"):SetText(CLASSICCLOCK_ALARM_ENABLED);
	alarmEnabledBtn:SetScript("OnClick", function()
		_Setting_Set("alarmEnabled", not Settings.alarmEnabled);
		if Settings.alarmEnabled then
			PlaySound("igMainMenuOptionCheckBoxOn");
			ClassicClock_StartCheckingAlarm();
		else
			PlaySound("igMainMenuOptionCheckBoxOff");
			if clockBtn.alarmFiring then ClassicClock_TurnOffAlarm(); end
		end
	end);

	-- 24-hour checkbox, chained below enable alarm
	militaryCheck = CreateFrame("CheckButton", "ClassicClockMilitaryTimeCheck",
		tm, "UICheckButtonTemplate");
	militaryCheck:SetWidth(24); militaryCheck:SetHeight(24);
	militaryCheck:SetPoint("TOPLEFT", alarmEnabledBtn, "BOTTOMLEFT", CONTENT_WIDTH - 34, -4);
	local milText = getglobal(militaryCheck:GetName() .. "Text");
	milText:SetText(CLASSICCLOCK_24HOURMODE);
	milText:ClearAllPoints();
	milText:SetPoint("RIGHT", militaryCheck, "LEFT", -4, 0);
	milText:SetFontObject(GameFontHighlightSmall);
	militaryCheck:SetScript("OnClick", function()
		ClassicClock_ToggleTimeFormat();
		if militaryCheck:GetChecked() then
			PlaySound("igMainMenuOptionCheckBoxOn");
		else
			PlaySound("igMainMenuOptionCheckBoxOff");
		end
	end);

	-- Local time checkbox, chained below 24hr checkbox
	localTimeCheck = CreateFrame("CheckButton", "ClassicClockLocalTimeCheck",
		tm, "UICheckButtonTemplate");
	localTimeCheck:SetWidth(24); localTimeCheck:SetHeight(24);
	localTimeCheck:SetPoint("TOPLEFT", militaryCheck, "BOTTOMLEFT", 0, -1);
	local ltText = getglobal(localTimeCheck:GetName() .. "Text");
	ltText:SetText(CLASSICCLOCK_LOCALTIME);
	ltText:ClearAllPoints();
	ltText:SetPoint("RIGHT", localTimeCheck, "LEFT", -4, 0);
	ltText:SetFontObject(GameFontHighlightSmall);
	localTimeCheck:SetScript("OnClick", function()
		_SetLocalTime(not Settings.localTime);
		if localTimeCheck:GetChecked() then
			PlaySound("igMainMenuOptionCheckBoxOn");
		else
			PlaySound("igMainMenuOptionCheckBoxOff");
		end
	end);

	-- Frame show/hide
	tm:SetScript("OnMouseDown", function()
		if arg1 == "LeftButton" then tm:StartMoving(); end
	end);
	tm:SetScript("OnMouseUp", function()
		tm:StopMovingOrSizing();
	end);

	tm:SetScript("OnShow", function()
		ClassicClock_Update();
		swCheck:SetChecked(StopwatchFrame and StopwatchFrame:IsShown());
		PlaySound("igCharacterInfoOpen");
	end);
	tm:SetScript("OnHide", function()
		PlaySound("igCharacterInfoClose");
	end);

	-- PLAYER_LOGOUT
	tm:RegisterEvent("PLAYER_LOGOUT");
	tm:SetScript("OnEvent", function()
		if event == "PLAYER_LOGOUT" then
			if not ClassicClockSavedVars then ClassicClockSavedVars = {}; end
			ClassicClockSavedVars.militaryTime = Settings.militaryTime;
			ClassicClockSavedVars.localTime    = Settings.localTime;
			ClassicClockSavedVars.alarmMessage = Settings.alarmMessage;
			ClassicClockSavedVars.alarmEnabled = Settings.alarmEnabled;
			ClassicClockSavedVars.showClockButton = Settings.showClockButton;
			ClassicClockSavedVars.alarmMaster     = Settings.alarmMaster;
			ClassicClockSavedVars.tooltipExtras   = Settings.tooltipExtras;
			ClassicClockSavedVars.alarmTime    = GameTime_ComputeMinutes(
				Settings.alarmHour, Settings.alarmMinute,
				Settings.militaryTime, Settings.alarmAM);
		end
	end);

	---------------------------------------------------------------------------
	-- ClassicClockClockButton
	---------------------------------------------------------------------------

	clockBtn = CreateFrame("Button", "ClassicClockClockButton", MinimapBackdrop);
	clockBtn:SetWidth(60); clockBtn:SetHeight(28);
	clockBtn:SetPoint("CENTER", MinimapBackdrop, "CENTER", 5, -50);
	clockBtn:SetHitRectInsets(8, 5, 3, 3);
	clockBtn:EnableMouse(true);
	clockBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp");
	clockBtn:SetFrameLevel(clockBtn:GetFrameLevel() + 2);

	local clockBg = clockBtn:CreateTexture(nil, "BORDER");
	clockBg:SetTexture("Interface\\AddOns\\ClassicClock\\Textures\\clockbackground");
	clockBg:SetAllPoints(clockBtn);
	clockBg:SetTexCoord(0.015625, 0.8125, 0.015625, 0.390625);

	clockTicker = clockBtn:CreateFontString(nil, "ARTWORK", "NumberFontNormal");
	clockTicker:SetPoint("CENTER", clockBtn, "CENTER", 1, 0);

	alarmFiredTex = clockBtn:CreateTexture(nil, "ARTWORK");
	alarmFiredTex:SetTexture("Interface\\AddOns\\ClassicClock\\Textures\\clockbackground");
	alarmFiredTex:SetAllPoints(clockBtn);
	alarmFiredTex:SetTexCoord(0.015625, 0.8125, 0.51625, 0.890625);
	alarmFiredTex:SetBlendMode("ADD");
	alarmFiredTex:Hide();

	clockBtn.alarmFiring       = false;
	clockBtn.checkAlarm        = false;
	clockBtn.checkAlarmWarning = false;
	clockBtn.prevShown         = Settings.showClockButton;

	-- Fills the tooltip; called on hover (so it isn't blank until the next tick)
	-- and once a second by the ticker while the cursor stays on the button.
	local function UpdateClockTooltip()
		GameTooltip:SetOwner(clockBtn, "ANCHOR_LEFT");
		if clockBtn.alarmFiring then
			if gsub(Settings.alarmMessage, "%s", "") ~= "" then
				GameTooltip:AddLine(Settings.alarmMessage,
					HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b, true);
				GameTooltip:AddLine(" ");
			end
			GameTooltip:AddLine(CLASSICCLOCK_ALARM_TOOLTIP_TURN_OFF);
		else
			GameTime_UpdateTooltip();
			GameTooltip:AddLine(" ");
			GameTooltip:AddLine(GAMETIME_TOOLTIP_TOGGLE_CLOCK);
		end
		GameTooltip:Show();
	end

	clockBtn:SetScript("OnEnter", function()
		clockBtn.showTooltip = true;
		UpdateClockTooltip();
	end);
	clockBtn:SetScript("OnLeave", function()
		GameTooltip:Hide();
		clockBtn.showTooltip = false;
	end);
	clockBtn:SetScript("OnClick", function()
		if clockBtn.alarmFiring then
			PlaySound("igMainMenuQuit");
			ClassicClock_TurnOffAlarm();
		elseif arg1 == "RightButton" and optionsPage then
			ClassicAPIOptionsKit:Open(optionsPage);
		else
			ClassicClock_Toggle();
		end
	end);
	if Settings.showClockButton then clockBtn:Show(); else clockBtn:Hide(); end

	-- C_Timer drives the clock once per second
	C_Timer.NewTicker(1, function()
		local newText = GameTime_GetTime(Settings.localTime);
		clockTicker:SetText(newText);
		tmTicker:SetText(newText);

		if Settings.alarmEnabled then
			if clockBtn.checkAlarm then
				ClassicClock_CheckAlarm();
			elseif _GetCurrentMinutes() ~= _GetAlarmMinutes() then
				-- FireAlarm stops checking; re-arm once the alarm minute has
				-- passed, so it fires again tomorrow but not twice in one minute.
				ClassicClock_StartCheckingAlarm();
			end
		end

		if clockBtn.showTooltip then
			UpdateClockTooltip();
		end
	end);

	-- Apply settings to UI now that everything exists
	if Settings.alarmEnabled then ClassicClock_StartCheckingAlarm(); end
	ClassicClock_Update();

	-- Last, and in a pcall: an options-page error must not stop the clock.
	local ok, err = pcall(BuildOptions);
	if not ok then geterrorhandler()(err); end
end); -- VARIABLES_LOADED
