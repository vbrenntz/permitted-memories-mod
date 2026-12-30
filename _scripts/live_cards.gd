extends Node

#New cards that reach the exes players already have, without a new exe.
#
#Cards are still added to card_list.gd, with their artwork in _resources/_card_artwork. When you publish,
#tools/deck_publisher.html puts every card from FIRST_ONLINE_CARD on in the same signed file as the NPC decks
#(see live_decks.gd) and copies their artworks to live/cards. This script adds the ones this exe doesn't have.
#	- It runs when the game opens, with the last file downloaded, so everything works without internet too.
#	- A newer file is only added while the intro is on screen. After that it waits for the next time the game opens.
#	- Each artwork is downloaded once and kept in ART_FOLDER. Until it's there, the card shows the card back.
#	- Only the normal version: alternate and overframe images still need a new exe.
#	- An effect this exe doesn't have in its code does nothing. New effects need a new exe.

#The first card that wasn't in the first exe with this script. Never change it: older exes need every card since then
const FIRST_ONLINE_CARD : String = "02000"
const ART_FOLDER : String = "user://cards/"
const CARD_FIELDS : Array = ["card_name", "attribute", "level", "atk", "def", "type", "count_as", "effect", "passcode"]
const MAX_ART_SIZE : int = 2 * 1024 * 1024
const DOWNLOADS_AT_ONCE : int = 4

var art_hashes : Dictionary = {} #card ID -> SHA-256 of its artwork, only for cards that came from the file
var arts_to_download : Array = []

#Called by live_decks.gd with the content of a valid file that is newer than this exe
func add_cards(file : Dictionary):
	var new_cards = file.get("cards")
	if not new_cards is Dictionary:
		return
	
	var ids : Array = new_cards.keys()
	ids.sort()
	for card_id in ids:
		#The shop and other places count on the IDs having no gaps
		if not is_valid_card(card_id, new_cards[card_id]) or int(card_id) > CardList.card_list.size():
			push_error("Online cards: " + String(card_id) + " isn't valid, it and the ones after it were ignored")
			break
		var card : Dictionary = with_whole_numbers(new_cards[card_id])
		art_hashes[card_id] = String(card.get("art", ""))
		card.erase("art")
		CardList.card_list[card_id] = card
	
	if file.get("pool") is Array:
		for card_id in file.pool:
			if CardList.card_list.has(card_id) and not card_id in CardList.general_card_pool:
				CardList.general_card_pool.append(card_id)
	
	GuardianStars.calculate_all_card_stars()
	print("Online cards: using revision ", file.revision, ", ", art_hashes.size(), " cards")

func is_valid_card(card_id, card) -> bool:
	return card_id is String and card_id.length() == 5 and card_id.is_valid_integer() and card_id >= FIRST_ONLINE_CARD \
		and card is Dictionary and card.has_all(CARD_FIELDS) and card.effect is Array

#JSON turns every number into a float, the game's code expects the ints of card_list.gd
func with_whole_numbers(value):
	match typeof(value):
		TYPE_REAL:
			return int(value) if value == floor(value) else value
		TYPE_ARRAY:
			var list : Array = []
			for item in value:
				list.append(with_whole_numbers(item))
			return list
		TYPE_DICTIONARY:
			var dictionary : Dictionary = {}
			for key in value:
				dictionary[key] = with_whole_numbers(value[key])
			return dictionary
	return value

#---------------------------------------------------------------------------------------------------
# Artwork
#---------------------------------------------------------------------------------------------------
func art_path(card_id : String) -> String:
	return ART_FOLDER + card_id + ".png"

#Used by CardSorter.get_artwork(). null = not here yet
func load_artwork(card_id : String) -> Texture:
	if not art_hashes.has(card_id):
		return null
	var file = File.new()
	if file.open(art_path(card_id), File.READ) != OK:
		return null
	var image = Image.new()
	var error = image.load_png_from_buffer(file.get_buffer(file.get_len()))
	file.close()
	if error != OK:
		return null
	image.fix_alpha_edges() #same as the import settings of the other artworks
	var texture = ImageTexture.new()
	texture.create_from_image(image, Texture.FLAG_FILTER)
	return texture

#The middle of the card back, for cards whose artwork is still missing
var _missing_artwork : Texture = null
func missing_artwork() -> Texture:
	if _missing_artwork == null:
		_missing_artwork = AtlasTexture.new()
		_missing_artwork.atlas = load("res://_resources/card_design/texture_back.png")
		_missing_artwork.region = Rect2(35, 111, 258, 258)
	return _missing_artwork

#Artworks that are missing, damaged or were replaced by a new one
func download_missing_artworks():
	arts_to_download = []
	var file = File.new()
	for card_id in art_hashes:
		if art_hashes[card_id] == "":
			continue
		if not file.file_exists(art_path(card_id)) or file.get_sha256(art_path(card_id)) != art_hashes[card_id]:
			arts_to_download.append(card_id)
	if arts_to_download.empty():
		return
	
	Directory.new().make_dir_recursive(ART_FOLDER)
	for _i in range(DOWNLOADS_AT_ONCE):
		var request = HTTPRequest.new()
		request.timeout = 30
		request.body_size_limit = MAX_ART_SIZE
		add_child(request)
		download_next(request)

func download_next(request : HTTPRequest):
	if arts_to_download.empty():
		request.queue_free()
		return
	var card_id : String = arts_to_download.pop_front()
	request.connect("request_completed", self, "_on_art_downloaded", [request, card_id], CONNECT_ONESHOT)
	if request.request(LiveDecks.URL.get_base_dir() + "/cards/" + card_id + ".png") != OK:
		request.queue_free()

func _on_art_downloaded(result, response_code, _headers, body, request, card_id):
	var hashing = HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	if body.size() > 0:
		hashing.update(body)
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		print("Online cards: couldn't download the artwork of ", card_id, " (result ", result, ", code ", response_code, ")")
	elif hashing.finish().hex_encode() != art_hashes[card_id]:
		print("Online cards: the artwork of ", card_id, " isn't the published one, ignored")
	else:
		var file = File.new()
		if file.open(art_path(card_id), File.WRITE) == OK:
			file.store_buffer(body)
			file.close()
			CardSorter.forget_artwork(card_id)
	#Whatever failed is tried again the next time the game opens
	call_deferred("download_next", request)
