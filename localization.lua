-- enUS strings defined unconditionally as the fallback for all locales
CLASSICCLOCK_TITLE                        = "Clock";
CLASSICCLOCK_SHOW_STOPWATCH               = "Show Stopwatch";
CLASSICCLOCK_ALARM_TIME                   = "Alarm Time";
CLASSICCLOCK_ALARM_MESSAGE                = "Alarm Message";
CLASSICCLOCK_ALARM_ENABLED                = "Enable Alarm";
CLASSICCLOCK_24HOURMODE                   = "24-Hour Clock";
CLASSICCLOCK_LOCALTIME                    = "Local Time";
CLASSICCLOCK_24HOUR                       = "%02d";
CLASSICCLOCK_24HOUR_TOOLTIP               = "%d:%02d";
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
GAMETIME_TOOLTIP_REALM_DATE              = "Realm Date";
GAMETIME_TOOLTIP_DAILY_RESET             = "Daily Reset";
CLASSICCLOCK_RESET_FORMAT                 = "%dh %02dm";
CLASSICCLOCK_WEEKDAYS                     = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" };
CLASSICCLOCK_MONTHS                       = { "Jan", "Feb", "Mar", "Apr", "May", "Jun",
                                              "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" };

-- AddOn Options page
CLASSICCLOCK_OPT_SUBTITLE                 = "Minimap clock, alarm and stopwatch. Click the minimap clock to set the alarm.";
CLASSICCLOCK_OPT_HEADER_CLOCK             = "Clock";
CLASSICCLOCK_OPT_HEADER_SOUND             = "Sound";
CLASSICCLOCK_OPT_SHOW_BUTTON              = "Show minimap clock";
CLASSICCLOCK_OPT_SHOW_BUTTON_TIP          = "The time button under the minimap";
CLASSICCLOCK_OPT_24HOUR_TIP               = "Show times as 13:00 instead of 1:00 PM";
CLASSICCLOCK_OPT_LOCALTIME                = "Use local time";
CLASSICCLOCK_OPT_LOCALTIME_TIP            = "Your computer's time instead of realm time";
CLASSICCLOCK_OPT_TOOLTIP_EXTRAS           = "Show date and daily reset in tooltip";
CLASSICCLOCK_OPT_TOOLTIP_EXTRAS_TIP       = "Realm date and time until the daily reset";
CLASSICCLOCK_OPT_MASTER                   = "Play alarms on the Master channel";
CLASSICCLOCK_OPT_MASTER_TIP               = "Heard even with sound effects muted";
CLASSICCLOCK_OPT_RESET_SW                 = "Reset stopwatch position";
CLASSICCLOCK_OPT_SLASH_HELP               = "/alarm opens the clock. /sw opens the stopwatch; /sw play, /sw pause, /sw reset, or /sw 5:00 to count down. Right-click the minimap clock to open this page. Key bindings are under Key Bindings > Classic Clock.";

-- Key bindings (Bindings_ClassicAPI.xml)
BINDING_HEADER_CLASSICCLOCK               = "Classic Clock";
BINDING_NAME_CLASSICCLOCK_TOGGLE          = "Toggle Clock";
BINDING_NAME_CLASSICCLOCK_STOPWATCH       = "Toggle Stopwatch";
BINDING_NAME_CLASSICCLOCK_STOPWATCH_PLAY  = "Play/Pause Stopwatch";
BINDING_NAME_CLASSICCLOCK_STOPWATCH_RESET = "Reset Stopwatch";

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
