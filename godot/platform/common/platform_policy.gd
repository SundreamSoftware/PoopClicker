class_name PlatformPolicy
extends Resource
## Runtime feature flags and public publishing identifiers. Never put secrets here.

@export var privacy_url := ""
@export var android_ads := true
@export var android_iap := true
@export var android_analytics := false
@export var android_game_services := false
@export var android_cloud := false
@export var android_achievements: Dictionary[String, String] = {}
@export var android_leaderboard := ""
@export var android_rewarded_unit := ""
@export var android_interstitial_unit := ""
@export var desktop_premium := true
@export var steam_app_id := 0
@export var steam_achievements: Dictionary[String, String] = {}
@export var steam_stats: Dictionary[String, String] = {}
@export var steam_cloud := false
@export var interstitial_enabled := true
@export var interstitial_session_age_ms: int
@export var interstitial_interval_ms: int
@export var interstitial_after_reward_ms: int
@export var interstitial_session_limit: int
@export var interstitial_flush_delay_sec: float
@export var boost_cooldown_ms: int
@export var income_duration_ms: int
@export var income_multiplier: int
@export var instant_seconds: int
