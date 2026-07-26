-- enUS strings defined unconditionally as the fallback for all locales
CLASSICCLOCK_TICKER                       = "Time";
CLASSICCLOCK_TITLE                        = "Clock";
CLASSICCLOCK_SHOW_STOPWATCH               = "Show Stopwatch";
CLASSICCLOCK_ALARM_TIME                   = "Alarm Time";
CLASSICCLOCK_ALARM_MESSAGE                = "Alarm Message";
CLASSICCLOCK_ALARM_ENABLED                = "Enable Alarm";
CLASSICCLOCK_24HOURMODE                   = "24-Hour Clock";
CLASSICCLOCK_LOCALTIME                    = "Local Time";
CLASSICCLOCK_24HOUR                       = "%02d";
CLASSICCLOCK_24HOUR_TOOLTIP               = "%d:%02d";
CLASSICCLOCK_MINUTE                       = ":%02d";
CLASSICCLOCK_AM                           = "AM";
CLASSICCLOCK_PM                           = "PM";
CLASSICCLOCK_ALARM_TOOLTIP_TURN_OFF       = "Click to turn off alarm";
GAMETIME_TOOLTIP_TOGGLE_CLOCK            = "Click to open Clock";
GAMETIME_TOOLTIP_GAME_TIME               = "Game Time";
GAMETIME_TOOLTIP_LOCAL_TIME              = "Local Time";
STOPWATCH_TITLE                          = "Stopwatch";
STOPWATCH_TIME_UNIT                      = "%02d";
NEWBIE_TOOLTIP_STOPWATCH_PLAYPAUSEBUTTON = "Play/Pause";
NEWBIE_TOOLTIP_STOPWATCH_RESETBUTTON     = "Reset";

-- Locale-specific overrides
local locale = GetLocale();

if locale == "zhCN" then
	CLOCK_TICKER_Y_OVERRIDE   = 3;
	STOPWATCH_LOCALE_TITLE_Y  = -1;
	STOPWATCH_LOCALE_TICKER_Y = 4;
elseif locale == "zhTW" then
	CLOCK_TICKER_Y_OVERRIDE   = 3;
	STOPWATCH_LOCALE_TITLE_Y  = -1;
	STOPWATCH_LOCALE_TICKER_Y = 5;
end
