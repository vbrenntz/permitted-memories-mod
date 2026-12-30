extends Node

#New cards, alternates, overframes and white cards that reach the exes players already have, without a new exe.
#
#Cards are still added to card_list.gd, with their artwork in _resources/_card_artwork. When you publish,
#tools/deck_publisher.html puts every card from FIRST_ONLINE_CARD on in the same signed file as the NPC decks
#(see live_decks.gd) and copies their artworks to live/cards. This script adds the ones this exe doesn't have.
#Alternate, overframe and white images of any card, old or new, are published the same way when they're new or replaced.
#	- It runs when the game opens, with the last file downloaded, so everything works without internet too.
#	- A newer file is only added while the intro is on screen. After that it waits for the next time the game opens.
#	- Each artwork is downloaded once and kept in ART_FOLDER. Until it's there, the card shows the card back (other versions: the normal artwork).
#	- An overframe of an old card also brings its "overframe_effect". Nothing else changes in the old cards.
#	- An effect this exe doesn't have in its code does nothing. New effects need a new exe.

#The first card that wasn't in the first exe with this script. Never change it: older exes need every card since then
const FIRST_ONLINE_CARD : String = "02000"
#The folders of _resources/_card_artwork with other versions of the cards, and the SHA-256 of the images that were in
#the first exe with this script. Every other image is published. Never change it, same reason as above.
const FIRST_IMAGES = {
	"alternate" : {
		"00074" : "5053d0e9ccc483ae0e1435c2c8d5e0834b3e1aeea75879f37dbb6b707eff059c",
		"00212" : "f1c7c2abbbb010cd8a5c9170fdd292f9a9b6da811191641a2557d57e3bd74bb0",
		"00240" : "50e4cec6fc312645c5ec45e351b11df833ce8edf2d9b2561f27e3ecd08024941",
		"00242" : "d11fb4fbf1482a41bff1917d1c9721a15fc67cac03bc1f49f8628334a4a51182",
		"00423" : "d5db180735de16bf1d9210b3fe7c990f46fd24b7e80990d041b88b949db8ffd8",
		"00883" : "1ead4184f532c743285fb6c8ff0065229e903796ededeba33692722f6f7893e8",
		"01040" : "74165caabaacfd19a2f5c84204dddc890d6aefc0becce006031cab9298db9c40",
		"01042" : "ac67653fb1b8e754cf45421533b66f2c1526ebb24adbcc38de81b79a970fbd58",
		"01051" : "213719d40124f6ed1b437fe8f6291618071236d83df189ace300b22a7d4faeb8",
		"01807" : "db8343572e90312188f2251e15a9e5b04c2b890b71635bd2672e9bc771464a7b",
		"01809" : "589b042b77bc55e96efcff577f0dfed12b15b464ec767aca26d1809a72b29ef2",
		"01934" : "a48a1653d5fa145cbd186c242903da8b9c3832a8114ffef0f156a51d5c57fc40",
	},
	"overframe" : {
		"00428" : "b6b01506c002e1dce2afb4c28d068e0b20e2c10188a6a97f1f65d17a63694b53",
		"00826" : "e8845555bf43abc210906244cc7305e756204db46463bc8e6da62326c9f03225",
		"00884" : "c768c4b957fe217110580a837823dcf69564d05da441d37278091a0394cd168a",
		"00902" : "8a53aedc29588164d0c7aec458954cb29b85f516362d120ed8b1a2bc8b51d235",
		"01579" : "9fa11fd833ac1f3e345178bcc958f19404f7cf445ae2628ab315fb046095e6ac",
		"01604" : "3c2dd5e7b07c8eb95872514009c69b30a78a04961a7fef4295a2c3758bfa4f9e",
		"01631" : "58e61e149403c406bfbaf926495b446cf43765ca1b5983ae6462a81bd88ce93f",
		"01641" : "322b681a421547aa1b61bc6024efef5f6f297c37651bcda6b83efbecfdc3a11b",
		"01648" : "6afa532e0811dd0b8b2033aee7d1b555f65b5c4cf7b9a3420858808504994139",
		"01687" : "6d529243cc7b8020fdc4376d7b976e901aae978780f34b64e06f9f7b5587ced4",
		"01733" : "f2e684412d0b2e14bbdc865a93db1ff0da777784ff2e2b68a1405bf2d509c8a2",
		"01807" : "5c94efbb6a71446f7e1b4fbfb779fbf43fc273cdf6b51bbb72b1e39d3cb5d6df",
		"01809" : "db1c8d8df9d3c254d4a338d2fb6d3b5eef5ad3419b4b3ef4aab7ba6eda433ff3",
		"01878" : "baaa3aaa854bbf3a011c9e96ce23b75aeaa3d8269baab51c8bfadb480abafa44",
		"01976" : "4d8bec239e209b80bea00d4067c2362880b7de01dd716605741ae02b04cd197c",
		"01977" : "177447d58772dcb4a82ab6d99a29b3abb4490738f237c6e6d0fbe628300acf8f",
		"01979" : "6ea0027e2ff07627f4ad4141732373df057fa42fe0259ba65aba7c2b06de8035",
		"01982" : "6a06363adfb9432b066ab0e259f3b849b3d4e8e2c377ec8244fe0eecf6032c1e",
		"01988" : "eca3cab4b9cfb5140a51e00a9afc98f23983bdaa90ce33770d72baf7a9bc965b",
		"01989" : "1a61afb9de224572cf9a65ee5b150b96814ac6b425373ec22cf30127187902f1",
		"01990" : "9c870977520cbfa19c0732d64c9e3ae87b5d8a7fe26710e01922667f94db1210",
		"01991" : "cb74b765b26315838dbfcd9f2044456d3e0f17b6a62a766857bd450cec6a2fba",
		"01992" : "0bef68b4672ce34d41bd93f10023c1a969f249376c01fb519bce84583ace4d6b",
		"01993" : "6b5287e14ff34a1e8f125a6ffbe04a2d819bd35fb29691a74b508602112aeb66",
		"01994" : "dff1d4d6d3e001f4da2574174949c92bf89a3ee4fab292aa7f3d837398f9071c",
		"01995" : "51488f5811734401d0462d9d4656d36a333204579b1d7c234f155791d94a8c7c",
		"01996" : "c85139a4fd0ca181008dce56e980a6bd49dfddaa74e15b9c682326b8ab29d23f",
		"01997" : "a422f73f6a156e1ad189fbe834046cff1523f1a47d330cdd0deeb7544c6bb978",
		"01998" : "32534de195f24c15fda08fcb315be77f634d549fbf05ed9478b5d5bbbcd79855",
		"01999" : "5f0fd57d5065d583cf14c21ddbe1714ee7bb85af4a3797e3b7ee13a8d36bb5c5",
	},
	"white" : {
		"00240" : "ada98c4a980f40d48362dad1a512982a1dfe608ad864c5a16721d50767a671bc",
	},
}

#Artworks are named by their path inside _card_artwork: "02000", "alternate/00240", "overframe/00240"
const ART_FOLDER : String = "user://cards/"
const CARD_FIELDS : Array = ["card_name", "attribute", "level", "atk", "def", "type", "count_as", "effect", "passcode"]
const MAX_ART_SIZE : int = 4 * 1024 * 1024
const DOWNLOADS_AT_ONCE : int = 4

var art_hashes : Dictionary = {} #artwork name -> SHA-256, only for artworks that came from the file
var arts_to_download : Array = []

#Called by live_decks.gd with the content of a valid file that is newer than this exe
func add_cards(file : Dictionary):
	var new_cards = file.get("cards", {})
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
	
	var images : Dictionary = file.get("images", {})
	for image_name in images:
		var parts : PoolStringArray = image_name.split("/")
		if parts.size() == 2 and FIRST_IMAGES.has(parts[0]) and CardList.card_list.has(parts[1]):
			art_hashes[image_name] = String(images[image_name])
	
	var overframe_effects : Dictionary = file.get("overframe_effects", {})
	for card_id in overframe_effects:
		if CardList.card_list.has(card_id):
			CardList.card_list[card_id][CardList.OVERFRAME_EFFECT_KEY] = with_whole_numbers(overframe_effects[card_id])
	
	GuardianStars.calculate_all_card_stars()
	forget_images()
	print("Online cards: using revision ", file.revision, ", ", new_cards.size(), " cards and ", images.size(), " other images")

#After this, every script looks again for which cards have other versions
func forget_images():
	AltCards.forget_artworks()
	Overframes.forget_artworks()
	WhiteCards.forget_artworks()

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
		if art_hashes[art_name] == "":
			continue
		if not file.file_exists(art_path(art_name)) or file.get_sha256(art_path(art_name)) != art_hashes[art_name]:
			arts_to_download.append(art_name)
	if arts_to_download.empty():
		return
	
	for folder in FIRST_IMAGES:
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
