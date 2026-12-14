class_name LeaderboardService
extends RefCounted
## The local weekly grade needs no network. Only a configured Play board can
## receive the all-time Daily Dump high score. No score is sent by default.

var _auth: AuthenticationService
var _board: String
var _high := 0

func setup(auth: AuthenticationService, policy: PlatformPolicy) -> void:
	_auth = auth
	_board = policy.android_leaderboard
	if auth.games and not _board.is_empty():
		auth.games.connect("scoreSubmitted", _submitted, CONNECT_DEFERRED)

func _submitted(success: bool, board: String) -> void:
	if board == _board and not success:
		_high = 0

func sync(save: Dictionary) -> void:
	if _board.is_empty() or not _auth.games or not _auth.signed_in:
		return
	var score := int(save.dailyDumpState.bestScore)
	if score > _high:
		_high = score
		_auth.games.call("submitScore", _board, score)
