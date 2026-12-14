class_name ReminderService
extends RefCounted

const DAY := 86400000
const KEYS := {
	1001: "REMINDER_BREAK", 1002: "REMINDER_DAILY",
	1003: "REMINDER_OFFLINE", 1004: "REMINDER_STREAK",
}
const CHANNEL := "poop_clicker"
var _plugin: Object
var _ready := false
var _economy: Dictionary

func setup(economy: Dictionary) -> void:
	_economy = economy
	if OS.has_feature("android") and Engine.has_singleton("NotificationSchedulerPlugin"):
		_plugin = Engine.get_singleton("NotificationSchedulerPlugin")
		_plugin.connect("initialization_completed", _initialized, CONNECT_DEFERRED)
		_plugin.call("initialize")

func _initialized() -> void:
	# Notification channels were introduced in API 26. The game also
	# supports API 24 and 25, where that native method cannot be called.
	if not Engine.has_singleton("JavaClassWrapper"):
		return
	var api: Object = Engine.get_singleton("JavaClassWrapper").call("wrap", "android.os.Build$VERSION")
	if not api:
		return
	if int(api.get("SDK_INT")) < 26:
		_ready = true
		return
	var result: int = _plugin.call("create_notification_channel", {
		"channel_id": CHANNEL, "channel_name": ProjectSettings.get_setting("application/config/name"),
		"channel_description": tr("REMINDER_CHANNEL"), "channel_importance": 3,
		"badge_enabled": false,
	})
	_ready = result == OK or result == ERR_ALREADY_EXISTS

func available() -> bool:
	return _ready

static func should_prompt(save: Dictionary) -> bool:
	return (save.settings.notifications and not save.tutorialFlags.get("notificationPromptShown", false)
		and save.sessionsCount >= 3 and save.bathroomBreakClaimsTotal >= 1)

func planned(save: Dictionary, now: int) -> Dictionary[int, int]:
	var times: Dictionary[int, int] = {}
	if not save.settings.notifications:
		return times
	var capacity := int(_economy.bathroomBreakMaxCharges) + int(save.paidBathroomChargeBonus)
	var ready_at := int(save.lastBathroomBreakGeneration) + int(_economy.bathroomBreakIntervalMs)
	if save.bathroomBreakCharges < capacity and ready_at > now:
		times[1001] = ready_at
	var warning := now - now % DAY + DAY - 7200000
	if warning > now:
		for challenge: Dictionary in save.dailyChallenges:
			if not challenge.completed:
				times[1002] = warning
				break
		if save.lastDailyClaim != Time.get_date_string_from_unix_time(int(now / 1000.0)):
			times[1004] = warning
	if save.highestPPS.m > 0:
		times[1003] = now + 28800000
	return times

func cancel() -> void:
	if _ready:
		for id: int in KEYS:
			_plugin.call("cancel", id)

func update(save: Dictionary, prompt: bool) -> void:
	if not _ready:
		return
	cancel()
	if not save.settings.notifications:
		return
	if not _plugin.call("has_post_notifications_permission"):
		if prompt and should_prompt(save):
			if _plugin.call("request_post_notifications_permission") == OK:
				save.tutorialFlags.notificationPromptShown = true
		return
	var now := int(Time.get_unix_time_from_system() * 1000)
	var plan := planned(save, now)
	for id: int in plan:
		_plugin.call("schedule", {
			"notification_id": id, "channel_id": CHANNEL, "small_icon_name": "ic_default_notification",
			"title": ProjectSettings.get_setting("application/config/name"), "content": tr(KEYS[id]),
			"delay": ceili((plan[id] - now) / 1000.0),
		})
