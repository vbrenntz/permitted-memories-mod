extends Node

#New cards, changes to any card, their images and the fusion recipes that reach the exes players already have,
#without a new exe.
#
#Everything is still edited in card_list.gd, fusions.gd and _resources/_card_artwork. When you publish,
#tools/deck_publisher.html compares them with tools/first_version.json (what the first exe with this script had) and puts
#everything that is different in the same signed file as the NPC decks (see live_decks.gd), and copies the images
#that are different to live/cards. This script puts all of that in the game.
#	- It runs when the game opens, with the last file downloaded, so everything works without internet too.
#	- A newer file is only used while the intro is on screen. After that it waits for the next time the game opens.
#	- Each image is downloaded once and kept in ART_FOLDER. Until it's there, the card keeps the image inside the exe,
#	  or shows the card back if it's a new card (alternates, overframes and white cards: the normal artwork).
#	- An effect this exe doesn't have in its code does nothing. New effects need a new exe.

#The folders of _resources/_card_artwork with other versions of the cards
const IMAGE_FOLDERS : Array = ["alternate", "overframe", "white"]

#Artworks are named by their path inside _card_artwork: "00240", "alternate/00240", "overframe/00240"
const ART_FOLDER : String = "user://cards/"
const CARD_FIELDS : Array = ["card_name", "attribute", "level", "atk", "def", "type", "count_as", "effect", "passcode"]
const MAX_ART_SIZE : int = 4 * 1024 * 1024
const DOWNLOADS_AT_ONCE : int = 4

var art_hashes : Dictionary = {} #artwork name -> SHA-256, only for artworks that came from the file
var arts_to_download : Array = []
var fusion_lists : Dictionary = {} #the lists of fusions.gd that came from the file, by the name of their variable

#Called by live_decks.gd with the content of a valid file that is newer than this exe
func add_cards(file : Dictionary):
	var cards : Dictionary = file.get("cards", {})
	var ids : Array = cards.keys()
	ids.sort()
	for card_id in ids:
		#The shop and other places count on the IDs having no gaps
		if not is_valid_card(card_id, cards[card_id]) or int(card_id) > CardList.card_list.size():
			push_error("Online cards: " + String(card_id) + " isn't valid, it and the ones after it were ignored")
			break
		CardList.card_list[card_id] = with_whole_numbers(cards[card_id])
	
	if file.get("pool") is Array:
		CardList.general_card_pool = only_known_cards(file.pool)
	
	fusion_lists = file.get("fusions", {})
	
	var images : Dictionary = file.get("images", {})
	for image_name in images:
		var folder : String = image_name.get_base_dir()
		if (folder == "" or folder in IMAGE_FOLDERS) and CardList.card_list.has(image_name.get_file()):
			art_hashes[image_name] = String(images[image_name])
	
	GuardianStars.calculate_all_card_stars()
	forget_images()
	print("Online cards: using revision ", file.revision, ", ", cards.size(), " cards, ", images.size(), " images, ", fusion_lists.size(), " fusion lists")

#After this, every script looks again for which cards have other versions
func forget_images():
	AltCards.forget_artworks()
	Overframes.forget_artworks()
	WhiteCards.forget_artworks()

func is_valid_card(card_id, card) -> bool:
	return card_id is String and card_id.length() == 5 and card_id.is_valid_integer() \
		and card is Dictionary and card.has_all(CARD_FIELDS) and card.effect is Array

func only_known_cards(ids : Array) -> Array:
	var known_cards : Array = []
	for card_id in ids:
		if CardList.card_list.has(card_id):
			known_cards.append(card_id)
	return known_cards

#Called by fusions.gd when it's created
func use_online_fusions(fusions : Node):
	for list_name in fusion_lists:
		if list_name in fusions and fusion_lists[list_name] is Dictionary:
			fusions.set(list_name, fusion_lists[list_name].duplicate(true))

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
func art_path(art_name : String) -> String:
	return ART_FOLDER + art_name + ".png"

#Does the card have this version ("alternate", "overframe" or "white"), in the exe or online?
func has_image(folder : String, card_id : String) -> bool:
	return art_hashes.has(folder + "/" + card_id) or ResourceLoader.exists("res://_resources/_card_artwork/" + folder + "/" + card_id + ".png")

#The online image, or the one in the exe. null = it's still being downloaded
func get_image(folder : String, card_id : String) -> Texture:
	var texture = load_artwork(folder + "/" + card_id)
	var path = "res://_resources/_card_artwork/" + folder + "/" + card_id + ".png"
	if texture == null and ResourceLoader.exists(path):
		texture = load(path)
	return texture

#Only online artworks. null = not here yet
func load_artwork(art_name : String) -> Texture:
	if not art_hashes.has(art_name):
		return null
	var file = File.new()
	if file.open(art_path(art_name), File.READ) != OK:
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
	for art_name in art_hashes:
		if not file.file_exists(art_path(art_name)) or file.get_sha256(art_path(art_name)) != art_hashes[art_name]:
			arts_to_download.append(art_name)
	if arts_to_download.empty():
		return
	
	for folder in IMAGE_FOLDERS:
		Directory.new().make_dir_recursive(ART_FOLDER + folder)
	for _i in range(DOWNLOADS_AT_ONCE):
		var request = HTTPRequest.new()
		request.timeout = 120
		request.body_size_limit = MAX_ART_SIZE
		add_child(request)
		download_next(request)

func download_next(request : HTTPRequest):
	if arts_to_download.empty():
		request.queue_free()
		return
	var art_name : String = arts_to_download.pop_front()
	request.connect("request_completed", self, "_on_art_downloaded", [request, art_name], CONNECT_ONESHOT)
	if request.request(LiveDecks.URL.get_base_dir() + "/cards/" + art_name + ".png") != OK:
		request.queue_free()

func _on_art_downloaded(result, response_code, _headers, body, request, art_name):
	var hashing = HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	if body.size() > 0:
		hashing.update(body)
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		print("Online cards: couldn't download the artwork of ", art_name, " (result ", result, ", code ", response_code, ")")
	elif hashing.finish().hex_encode() != art_hashes[art_name]:
		print("Online cards: the artwork of ", art_name, " isn't the published one, ignored")
	else:
		var file = File.new()
		if file.open(art_path(art_name), File.WRITE) == OK:
			file.store_buffer(body)
			file.close()
			CardSorter.forget_artwork(art_name)
			forget_images()
	#Whatever failed is tried again the next time the game opens
	call_deferred("download_next", request)
