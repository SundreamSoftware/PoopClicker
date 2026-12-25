class_name GamePanels extends VBoxContainer
## Shared by portrait navigation and the persistent desktop sidebar.

signal navigate(tab: String)

var game: GameSession
var page: PanelPage
var locale: String
var state: Dictionary


func setup(session: GameSession) -> void:
	game = session
	size_flags_vertical = SIZE_EXPAND_FILL
	size_flags_horizontal = SIZE_EXPAND_FILL


func open(tab: String) -> void:
	if page:
		remove_child(page)
		page.queue_free()
		page = null
	match tab:
		"more", "preferences", "rewards": page = MenuPage.new()
		"shop", "quick", "boosts", "packages", "inventory": page = ShopPage.new()
		"journey", "store": page = JourneyPage.new()
		"daily": page = DailyPage.new()
		"rooms": page = EraPage.new() if game.save.has("era") else RoomPage.new()
		"repairs": page = RoomPage.new()
		"achieve", "collection": page = CollectionPage.new()
		"flush": page = PrestigePage.new()
		"stats", "settings", "display", "audio", "privacy", "save", "about": page = OptionsPage.new()
		_: return
	locale = TranslationServer.get_locale()
	state = game.save
	page.navigate.connect(navigate.emit)
	add_child(page)
	page.setup(game, tab)


func refresh() -> void:
	if not page or not is_visible_in_tree():
		return
	var handles_locale := page is OptionsPage and page.tab != "stats"
	if not is_same(state, game.save) or (locale != TranslationServer.get_locale() and not handles_locale):
		open(page.tab)
	else:
		# Settings restore focus by stable control name across a locale switch.
		locale = TranslationServer.get_locale()
		page.refresh()
