local _, ns = ...
-- game sounds only: SOUNDKIT name, with its numeric ID as a fallback
ns.SOUNDS = {
	{ key = "raid",    name = "Raid warning",       kit = "RAID_WARNING", id = 8959 },
	{ key = "boss",    name = "Boss emote warning", kit = "RAID_BOSS_EMOTE_WARNING", id = 12197 },
	{ key = "whisper", name = "Boss whisper warning", kit = "UI_RAID_BOSS_WHISPER_WARNING", id = 37666 },
	{ key = "alarm1",  name = "Alarm clock 1",      kit = "ALARM_CLOCK_WARNING_1", id = 12867 },
	{ key = "alarm2",  name = "Alarm clock 2",      kit = "ALARM_CLOCK_WARNING_2", id = 12888 },
	{ key = "alarm",   name = "Alarm clock 3",      kit = "ALARM_CLOCK_WARNING_3", id = 12889 },
	{ key = "ready",   name = "Ready check",        kit = "READY_CHECK", id = 8960 },
	{ key = "queue",   name = "Battleground ready", kit = "PVP_THROUGH_QUEUE", id = 8459 },
	{ key = "quest",   name = "Quest complete",     kit = "IG_QUEST_LIST_COMPLETE", id = 878 },
	{ key = "whisperin", name = "Whisper received", kit = "TELL_MESSAGE", id = 3081 },
	{ key = "ping",    name = "Map ping",           kit = "MAP_PING", id = 3175 },
	{ key = "coin",    name = "Coin (quiet)",       kit = "LOOT_WINDOW_COIN_SOUND", id = 120 },
}
