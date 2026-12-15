-- Stopwatch.lua
-- Native 1.12.1 stopwatch implementation built entirely in Lua (no XML).
-- Requires C_Timer.NewTicker (backported in this client).
--
-- 1.12.1 SetScript callbacks do NOT receive self as a parameter.
-- Signatures: OnUpdate(elapsed), OnEvent(event), OnClick(button),
--             OnMouseDown(button), OnMouseUp(button), OnShow/OnHide/OnLoad().
-- All handlers below reference the frame via the closed-over upvalue instead.

-- ClassicAPI too old (see classicapi_check.lua): build nothing, not even /sw.
if CLASSICCLOCK_CLASSICAPI_MISSING then return end

-------------------------------------------------------------------------------
-- Constants
-------------------------------------------------------------------------------

local MAX_TIMER_SEC = 99*3600 + 59*60 + 59;   -- 99:59:59

local TAB_FADE_IN_SPEED  = 1 / 0.3;     -- alpha units per second
local TAB_FADE_OUT_SPEED = 1 / 0.3;

-------------------------------------------------------------------------------
-- Slash commands
-------------------------------------------------------------------------------

-- /sw              toggle the window
-- /sw play|pause   start or pause
-- /sw reset        stop and zero (also "clear", "stop")
-- /sw [[h:]m:]s    count down, e.g. /sw 30, /sw 5:00, /sw 1:30:00
local function Stopwatch_Usage()
	DEFAULT_CHAT_FRAME:AddMessage("Stopwatch: /sw [play | pause | reset | [[h:]m:]s]  e.g. /sw 5:00", 1, 1, 0);
end

SLASH_STOPWATCH1 = "/stopwatch";
SLASH_STOPWATCH2 = "/sw";
SlashCmdList["STOPWATCH"] = function(msg)
	local text = strlower(gsub(msg or "", "^%s*(.-)%s*$", "%1"));
	if text == "" then
		Stopwatch_Toggle();
	elseif text == "play" then
		StopwatchFrame:Show();
		Stopwatch_Play();
	elseif text == "pause" then
		Stopwatch_Pause();
	elseif text == "reset" or text == "clear" or text == "stop" then
		Stopwatch_Clear();
	elseif string.find(text, "^%d+$") or string.find(text, "^%d+:%d+$")
		or string.find(text, "^%d+:%d+:%d+$") then
		local parts = {};
		for n in string.gfind(text, "%d+") do tinsert(parts, tonumber(n)); end
		local count = getn(parts);
		if count == 3 then
			Stopwatch_StartCountdown(parts[1], parts[2], parts[3]);
		elseif count == 2 then
			Stopwatch_StartCountdown(0, parts[1], parts[2]);
		else
			Stopwatch_StartCountdown(0, 0, parts[1]);
		end
	else
		Stopwatch_Usage();
	end
end;

-------------------------------------------------------------------------------
-- Frame construction
-------------------------------------------------------------------------------

local sw = CreateFrame("Frame", "StopwatchFrame", UIParent);
sw:SetWidth(132);
sw:SetHeight(44);
local function Stopwatch_SetDefaultPosition()
	sw:ClearAllPoints();
	sw:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -250, -300);
end
Stopwatch_SetDefaultPosition();
sw:SetToplevel(true);
sw:EnableMouse(true);
sw:SetMovable(true);
sw:SetClampedToScreen(true);
sw:SetFrameStrata("DIALOG");
sw:Hide();

-- Background textures (left body + right endcap, matching original TexCoords)
local bgLeft = sw:CreateTexture("StopwatchFrameBackgroundLeft", "BACKGROUND");
bgLeft:SetTexture("Interface\\AddOns\\ClassicClock\\Textures\\TimerBackground");
bgLeft:SetWidth(122);
bgLeft:SetHeight(29);
bgLeft:SetPoint("BOTTOMLEFT", sw, "BOTTOMLEFT", 0, 0);
bgLeft:SetTexCoord(0.046875, 1.0, 0, 0.453125);

local bgRight = sw:CreateTexture(nil, "BACKGROUND");
bgRight:SetTexture("Interface\\AddOns\\ClassicClock\\Textures\\TimerBackground");
bgRight:SetWidth(10);
bgRight:SetHeight(29);
bgRight:SetPoint("LEFT", bgLeft, "RIGHT", 0, 0);
bgRight:SetTexCoord(0.0, 0.078125, 0.46875, 0.921875);

-------------------------------------------------------------------------------
-- Tab frame (title bar + close button) -- fades in on hover
-------------------------------------------------------------------------------

local tab = CreateFrame("Frame", "StopwatchTabFrame", sw);
tab:SetWidth(126);
tab:SetHeight(16);
tab:SetPoint("TOP", sw, "TOP", 0, 0);
tab:EnableMouse(false);
tab:SetAlpha(0);

local tabLeft = tab:CreateTexture("StopwatchTabFrameLeft", "BACKGROUND");
tabLeft:SetTexture("Interface\\ChatFrame\\ChatFrameTab");
tabLeft:SetWidth(7);
tabLeft:SetPoint("LEFT",   tab, "LEFT",   0, 0);
tabLeft:SetPoint("TOP",    tab, "TOP",    0, 0);
tabLeft:SetPoint("BOTTOM", tab, "BOTTOM", 0, 0);
tabLeft:SetTexCoord(0.03125, 0.140625, 0.28125, 1.0);

local tabMid = tab:CreateTexture("StopwatchTabFrameMiddle", "BACKGROUND");
tabMid:SetTexture("Interface\\ChatFrame\\ChatFrameTab");
tabMid:SetWidth(112);
tabMid:SetPoint("LEFT",   tabLeft, "RIGHT",  0, 0);
tabMid:SetPoint("TOP",    tab,     "TOP",    0, 0);
tabMid:SetPoint("BOTTOM", tab,     "BOTTOM", 0, 0);
tabMid:SetTexCoord(0.140625, 0.859375, 0.28125, 1.0);

local tabRight = tab:CreateTexture("StopwatchTabFrameRight", "BACKGROUND");
tabRight:SetTexture("Interface\\ChatFrame\\ChatFrameTab");
tabRight:SetWidth(7);
tabRight:SetPoint("LEFT",   tabMid, "RIGHT",  0, 0);
tabRight:SetPoint("TOP",    tab,    "TOP",    0, 0);
tabRight:SetPoint("BOTTOM", tab,    "BOTTOM", 0, 0);
tabRight:SetTexCoord(0.859375, 0.96875, 0.28125, 1.0);

local title = tab:CreateFontString(nil, "BACKGROUND", "GameFontNormalSmall");
-- zhCN/zhTW fonts sit differently; localization.lua sets the override
title:SetPoint("TOP", tab, "TOP", 0, STOPWATCH_LOCALE_TITLE_Y or -3);
title:SetJustifyH("CENTER");
title:SetText(STOPWATCH_TITLE);

-- Close button (uses UIPanelCloseButton template)
local closeBtn = CreateFrame("Button", "StopwatchCloseButton", tab, "UIPanelCloseButton");
closeBtn:SetWidth(20);
closeBtn:SetHeight(20);
closeBtn:SetPoint("TOPRIGHT", tab, "TOPRIGHT", 1, 1);
closeBtn:SetScript("OnClick", function()
	PlaySound("igMainMenuQuit");
	sw:Hide();
end);
-- Pass mouse motion on, so moving onto the button doesn't count as leaving
-- the stopwatch (which would fade the tab out). ClassicAPI frame method.
if closeBtn.SetPropagateMouseMotion then closeBtn:SetPropagateMouseMotion(true); end

-------------------------------------------------------------------------------
-- Ticker sub-frame (HH:MM:SS display)
-------------------------------------------------------------------------------

local ticker = CreateFrame("Frame", "StopwatchTicker", sw);
ticker:SetWidth(100);
ticker:SetHeight(20);
ticker:SetPoint("BOTTOMRIGHT", sw, "BOTTOMRIGHT", -49, STOPWATCH_LOCALE_TICKER_Y or 3);
ticker:EnableMouse(false);
ticker.timer   = 0;
ticker.reverse = false;

-- FontStrings mirroring original XML layout: SS | : | MM | : | HH (right to left)
local fsSecond = ticker:CreateFontString(nil, "BACKGROUND", "GameFontHighlightLarge");
fsSecond:SetPoint("TOPRIGHT", ticker, "TOPRIGHT", 0, 0);
fsSecond:SetJustifyH("CENTER");

local colon1 = ticker:CreateFontString(nil, "BACKGROUND", "GameFontHighlightLarge");
colon1:SetPoint("TOPRIGHT", ticker, "TOPRIGHT", -22, 0);
colon1:SetText(":");

local fsMinute = ticker:CreateFontString(nil, "BACKGROUND", "GameFontHighlightLarge");
fsMinute:SetPoint("TOPRIGHT", ticker, "TOPRIGHT", -27, 0);
fsMinute:SetJustifyH("CENTER");

local colon2 = ticker:CreateFontString(nil, "BACKGROUND", "GameFontHighlightLarge");
colon2:SetPoint("TOPRIGHT", ticker, "TOPRIGHT", -49, 0);
colon2:SetText(":");

local fsHour = ticker:CreateFontString(nil, "BACKGROUND", "GameFontHighlightLarge");
fsHour:SetPoint("TOPRIGHT", ticker, "TOPRIGHT", -54, 0);
fsHour:SetJustifyH("CENTER");

-------------------------------------------------------------------------------
-- Play/Pause and Reset buttons
-------------------------------------------------------------------------------

local resetBtn = CreateFrame("Button", "StopwatchResetButton", sw);
resetBtn:SetWidth(24);
resetBtn:SetHeight(24);
resetBtn:SetPoint("BOTTOMRIGHT", sw, "BOTTOMRIGHT", -2, 3);
resetBtn:SetNormalTexture("Interface\\AddOns\\ClassicClock\\Textures\\ResetButton");
resetBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight");
resetBtn:GetHighlightTexture():SetBlendMode("ADD");
resetBtn:SetScript("OnClick", function()
	Stopwatch_Clear();
	PlaySound("igMainMenuOptionCheckBoxOff");
end);

local playBtn = CreateFrame("Button", "StopwatchPlayPauseButton", sw);
playBtn:SetWidth(24);
playBtn:SetHeight(24);
playBtn:SetPoint("RIGHT", resetBtn, "LEFT", 5, 0);
playBtn:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up");
playBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight");
playBtn:GetHighlightTexture():SetBlendMode("ADD");
playBtn.playing = false;
playBtn:SetScript("OnClick", function()
	if playBtn.playing then
		Stopwatch_Pause();
		PlaySound("igMainMenuOptionCheckBoxOff");
	else
		Stopwatch_Play();
		PlaySound("igMainMenuOptionCheckBoxOn");
	end
end);

-- Tooltips, and motion passed on to the stopwatch frame (see closeBtn).
local function Stopwatch_SetupButton(btn, tooltipText)
	if btn.SetPropagateMouseMotion then btn:SetPropagateMouseMotion(true); end
	btn:SetScript("OnEnter", function()
		GameTooltip:SetOwner(btn, "ANCHOR_RIGHT");
		GameTooltip:SetText(tooltipText);
	end);
	btn:SetScript("OnLeave", function() GameTooltip:Hide(); end);
end
Stopwatch_SetupButton(playBtn,  NEWBIE_TOOLTIP_STOPWATCH_PLAYPAUSEBUTTON);
Stopwatch_SetupButton(resetBtn, NEWBIE_TOOLTIP_STOPWATCH_RESETBUTTON);

-------------------------------------------------------------------------------
-- Timer tick (C_Timer driven) -- updates display every 0.05s while playing
-------------------------------------------------------------------------------

local tickerHandle = nil;
local lastTick;

local function StopwatchTicker_Update()
	local t = ticker.timer;
	local h = min(floor(t / 3600), 99);
	local m = mod(floor(t / 60), 60);
	local s = mod(t, 60);
	fsHour:SetText(string.format(STOPWATCH_TIME_UNIT, h));
	fsMinute:SetText(string.format(STOPWATCH_TIME_UNIT, m));
	fsSecond:SetText(string.format(STOPWATCH_TIME_UNIT, s));
end

local TICK_INTERVAL = 0.05;

local function OnTick()
	local now     = GetTime();
	local elapsed = now - lastTick;
	lastTick      = now;

	if ticker.reverse then
		ticker.timer = ticker.timer - elapsed;
		if ticker.timer <= 0 then
			ticker.timer = 0;
			StopwatchTicker_Update();
			Stopwatch_FinishCountdown();
			return;
		end
	else
		ticker.timer = ticker.timer + elapsed;
	end
	StopwatchTicker_Update();
end

-------------------------------------------------------------------------------
-- Tab hover fade
-- OnEnter/OnLeave instead of polling MouseIsOver every frame; the buttons
-- propagate mouse motion, so hovering them keeps the frame "entered".
-- The fade time scales with the distance left, so a reversed fade
-- keeps the same speed.
-------------------------------------------------------------------------------

sw:SetScript("OnEnter", function()
	local a = tab:GetAlpha();
	UIFrameFadeIn(tab, (1 - a) / TAB_FADE_IN_SPEED, a, 1);
end);

sw:SetScript("OnLeave", function()
	local a = tab:GetAlpha();
	UIFrameFadeOut(tab, a / TAB_FADE_OUT_SPEED, a, 0);
end);

-------------------------------------------------------------------------------
-- Drag
-------------------------------------------------------------------------------

sw:SetScript("OnMouseDown", function()
	if arg1 ~= "LeftButton" then return; end
	sw:StartMoving();
end);

sw:SetScript("OnMouseUp", function()
	sw:StopMovingOrSizing();
end);

-------------------------------------------------------------------------------
-- Show / Hide
-------------------------------------------------------------------------------

sw:SetScript("OnShow", function()
	if ClassicClockStopwatchCheck then
		ClassicClockStopwatchCheck:SetChecked(true);
	end
end);

sw:SetScript("OnHide", function()
	UIFrameFadeRemoveFrame(tab);
	tab:SetAlpha(0);
	if ClassicClockStopwatchCheck then
		ClassicClockStopwatchCheck:SetChecked(false);
	end
end);

-------------------------------------------------------------------------------
-- Position persistence via SavedVariablesPerCharacter (ClassicClockStopWatchOptions,
-- the name the TOC declares; earlier versions wrote a global the client never saved)
-------------------------------------------------------------------------------

sw:RegisterEvent("VARIABLES_LOADED");
sw:RegisterEvent("PLAYER_LOGOUT");

sw:SetScript("OnEvent", function()
	if event == "VARIABLES_LOADED" then
		if not ClassicClockStopWatchOptions then
			ClassicClockStopWatchOptions = {};
		end
		if ClassicClockStopWatchOptions.x and ClassicClockStopWatchOptions.y then
			sw:ClearAllPoints();
			sw:SetPoint("CENTER", UIParent, "BOTTOMLEFT",
				ClassicClockStopWatchOptions.x, ClassicClockStopWatchOptions.y);
		end
	elseif event == "PLAYER_LOGOUT" then
		if not ClassicClockStopWatchOptions then
			ClassicClockStopWatchOptions = {};
		end
		local cx, cy = sw:GetCenter();
		if cx then
			ClassicClockStopWatchOptions.x = cx;
			ClassicClockStopWatchOptions.y = cy;
		end
	end
end);

-------------------------------------------------------------------------------
-- Public API (mirrors the original global functions)
-------------------------------------------------------------------------------

-- AddOn Options "Reset stopwatch position" button
function Stopwatch_ResetPosition()
	if ClassicClockStopWatchOptions then
		ClassicClockStopWatchOptions.x = nil;
		ClassicClockStopWatchOptions.y = nil;
	end
	Stopwatch_SetDefaultPosition();
end

function Stopwatch_Toggle()
	if sw:IsShown() then
		sw:Hide();
	else
		sw:Show();
	end
end

function Stopwatch_Play()
	if playBtn.playing then return; end
	playBtn.playing = true;
	lastTick = GetTime();
	tickerHandle = C_Timer.NewTicker(TICK_INTERVAL, OnTick);
	playBtn:SetNormalTexture("Interface\\AddOns\\ClassicClock\\Textures\\PauseButton");
end

function Stopwatch_Pause()
	if not playBtn.playing then return; end
	playBtn.playing = false;
	if tickerHandle then
		tickerHandle:Cancel();
		tickerHandle = nil;
	end
	playBtn:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up");
end

function Stopwatch_IsPlaying()
	return playBtn.playing;
end

function Stopwatch_Clear()
	Stopwatch_Pause();
	ticker.timer   = 0;
	ticker.reverse = false;
	StopwatchTicker_Update();
end

function Stopwatch_FinishCountdown()
	Stopwatch_Clear();
	-- Channel from the "alarm on Master" option (ClassicClock.lua); Master is
	-- heard even with sound effects muted.
	PlaySoundFile("Interface\\AddOns\\ClassicClock\\Sounds\\alarmclockwarning3.ogg",
		ClassicClock_SoundChannel and ClassicClock_SoundChannel() or "Master");
end

function Stopwatch_StartCountdown(hour, minute, second)
	local sec = 0;
	if hour   then sec = sec + hour   * 3600; end
	if minute then sec = sec + minute * 60;   end
	if second then sec = sec + second;         end
	if sec == 0 then
		Stopwatch_Toggle();
		return;
	end
	sec = min(max(sec, 0), MAX_TIMER_SEC);
	ticker.timer   = sec;
	ticker.reverse = true;
	StopwatchTicker_Update();
	sw:Show();
	Stopwatch_Play();
end

-- Initialise display so 00:00:00 shows from the first /sw open
StopwatchTicker_Update();
