extends Node

#WHITE CARDS (autoload "WhiteCards")
#A "white" card is a version of a monster in the style of the first Japanese cards: a plain white card with a
#black glitter border, a black and white drawing under a see-through rainbow foil, and only the name, level
#stars, ATK and DEF written on it.
#
#HOW TO ADD A WHITE CARD: put its artwork in ARTWORK_FOLDER named after the card ID (e.g. "00240.png" for
#Blue-Eyes White Dragon) and open the project in Godot once so the image is imported. The artwork can be any
#normal color picture, 258x258 or bigger (512x512 is the best): the game turns it into a black and white manga
#drawing by itself. Pictures that are already black and white are shown as they are.
#To send it to the exes players already have, publish it with tools/deck_publisher.html (see live_cards.gd).
#That's all: from then on, every time a duel drops that card it has DROP_CHANCE to be the white one.
#
#White cards are owned and put in decks exactly like alternates (see alt_cards.gd, variant "white"):
#	PlayerData.player_white_trunk : {card_id : copies} -> 0 to 3 each, separate from the normal copies
#	PlayerData.player_deck_white  : {card_id : copies} -> how many copies in 'player_deck' are white
#	list_of_player_decks[deck].white, deck builder / reward key "ID_white", duel flag this_card_flags.white_id
#A card can have an alternate and a white version. One drop is never both, see AltCards.roll_variant().

const DROP_CHANCE : float = 0.02 #2% chance for a dropped monster to be the white version
const ARTWORK_FOLDER : String = "white" #inside _resources/_card_artwork

const RAINBOW_STRENGTH : float = 0.6 #rainbow over the drawing: 0.0 = only black and white, 1.0 = as strong as the alternates
const GLITTER_STRENGTH : float = 1.0
const INK_STRENGTH : float = 1.0 #black and white filter: 0.0 = plain grey picture, 1.0 = manga ink

#FOR TESTING: beating TEST_DUELIST always gives TEST_CARD's white version as the first reward (if it has one).
#Leave TEST_DUELIST as "" to turn it off.
const TEST_DUELIST : String = ""
const TEST_CARD : String = "00240" #Blue-Eyes White Dragon

#---------------------------------------------------------------------------------------------------
# Which cards have a white version
#---------------------------------------------------------------------------------------------------
var _has_artwork_cache : Dictionary = {}
func has_artwork(card_id : String) -> bool:
	if not _has_artwork_cache.has(card_id):
		_has_artwork_cache[card_id] = LiveCards.has_image(ARTWORK_FOLDER, card_id)
	return _has_artwork_cache[card_id]

func can_be_white(card_id : String) -> bool:
	if not CardList.card_list.has(card_id):
		return false
	if CardList.card_list[card_id].attribute in ["spell", "trap"]:
		return false
	return has_artwork(card_id)

func get_all_white_ids() -> Array:
	var white_ids : Array = []
	for card_id in CardList.card_list.keys():
		if can_be_white(card_id):
			white_ids.append(card_id)
	return white_ids

#---------------------------------------------------------------------------------------------------
# Artwork
#---------------------------------------------------------------------------------------------------
const ARTWORK_PIXELS : int = 512 #every artwork is resized to this
const COLOR_LIMIT : float = 0.06 #average color saturation (0 to 1) from which a picture counts as a color one

#Every artwork is prepared once, the first time it's shown: cut to a square, resized and measured.
#The black and white manga look itself is made in FOIL_SHADER_CODE.
var _artwork_cache : Dictionary = {}
var _tones_cache : Dictionary = {} #card_id -> what measure_tones() returned
func get_artwork(card_id : String) -> Texture:
	if not _artwork_cache.has(card_id):
		prepare_artwork(card_id, load_artwork_image(card_id))
	return _artwork_cache[card_id]

#The picture as it is in the file. This and has_artwork() are the only places that look into ARTWORK_FOLDER
func load_artwork_image(card_id : String) -> Image:
	var texture = LiveCards.get_image(ARTWORK_FOLDER, card_id)
	if texture == null: #still being downloaded, the normal artwork is turned into a drawing until then
		texture = CardSorter.get_artwork(card_id)
	if texture is AtlasTexture: #not even the normal artwork is here
		texture = texture.atlas
	return texture.get_data()

func forget_artworks():
	_has_artwork_cache.clear()
	_artwork_cache.clear()
	_tones_cache.clear()
	_art_materials.clear()

func prepare_artwork(card_id : String, image : Image):
	if image.is_compressed():
		var _error = image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGB8)
	var side : int = int(min(image.get_width(), image.get_height()))
	if image.get_width() != image.get_height():
		image = image.get_rect(Rect2((image.get_width() - side) / 2, (image.get_height() - side) / 2, side, side))
	if side != ARTWORK_PIXELS:
		image.resize(ARTWORK_PIXELS, ARTWORK_PIXELS, Image.INTERPOLATE_LANCZOS)
	_tones_cache[card_id] = measure_tones(image)
	image.generate_mipmaps() #the ink filter uses them as blurred copies of the picture
	var texture = ImageTexture.new()
	texture.create_from_image(image, Texture.FLAG_FILTER | Texture.FLAG_MIPMAPS)
	_artwork_cache[card_id] = texture

#The darkest and brightest tones of a picture (they become black and white), and if it's a color picture.
#Black and white pictures keep their own tones.
func measure_tones(image : Image) -> Dictionary:
	#Measured on a small copy, it's much faster and the result is the same
	var small : Image = image.duplicate()
	small.resize(48, 48, Image.INTERPOLATE_BILINEAR)
	var tones : Array = []
	var saturation : float = 0.0
	small.lock()
	for y in range(48):
		for x in range(48):
			var color : Color = small.get_pixel(x, y)
			tones.append(color.r * 0.299 + color.g * 0.587 + color.b * 0.114)
			saturation += max(color.r, max(color.g, color.b)) - min(color.r, min(color.g, color.b))
	small.unlock()
	if saturation / tones.size() < COLOR_LIMIT:
		return {"is_color" : false, "darkest" : 0.0, "brightest" : 1.0}
	tones.sort()
	var darkest : float = tones[int(tones.size() * 0.03)]
	var brightest : float = tones[int(tones.size() * 0.97)]
	return {"is_color" : true, "darkest" : darkest, "brightest" : max(brightest, darkest + 0.2)}

#---------------------------------------------------------------------------------------------------
# Visuals
#---------------------------------------------------------------------------------------------------
#All positions are in card_design pixels
const CARD_SIZE : Vector2 = Vector2(330, 482)
const CARD_POSITION : Vector2 = Vector2(0, -1) #top left corner
const ART_SIZE : float = 258.0
const ART_CENTER : Vector2 = Vector2(165, 225)
const NAME_LEFT : float = 34.0
const NAME_BASELINE : float = 49.0
const NAME_WIDTH : float = 262.0 #longer names are squeezed to fit
const STAR_SIZE : float = 21.0
const STAR_GAP : float = 23.4 #distance between two stars. The last one is at STARS_RIGHT
const STARS_RIGHT : Vector2 = Vector2(286, 74.5)
const STATS_RIGHT : float = 293.0
const ATK_BASELINE : float = 403.0
const DEF_BASELINE : float = 445.0
const INK : Color = Color(0.09, 0.09, 0.11)

#The fonts are made at double size and shown at half size, so they stay sharp in the card viewer
const TEXT_SCALE : float = 0.5
const NAME_FONT_SIZE : int = 52
const STATS_FONT_SIZE : int = 86

#Turns a card's design into the white one, or back into the normal one. Call it at the end of
#update_card_information, after AltCards.apply_design. 'card_design' is the same Control used there.
#Only what the white card changes is saved and put back, and only on card nodes that were white.
func apply_design(card_design : Node, card_id : String, is_white : bool):
	if not is_white or not can_be_white(card_id):
		if card_design.get_meta("white_on", false):
			restore_design(card_design)
		return
	
	var artwork : Sprite = card_design.get_node("artwork")
	var card_name : Label = card_design.get_node("card_name")
	var features : Node2D = card_design.get_node("monster_features")
	var atk : Label = features.get_node("atk_def/atk")
	var def : Label = features.get_node("atk_def/def")
	
	if not card_design.get_meta("white_on", false):
		card_design.set_meta("white_on", true)
		card_design.set_meta("white_saved_art", [artwork.position, artwork.scale])
		for label in [card_name, atk, def]:
			label.set_meta("white_saved", [label.get_font("font"), label.rect_position, label.rect_size, label.rect_scale])
		#the name's horizontal scale was already set for this card, but the vertical one never changes
	
	#The white card replaces the background and the frame
	for node in get_replaced_nodes(card_design):
		node.hide()
	var base : Sprite = card_design.get_node_or_null("white_base")
	var stars : Node2D = card_design.get_node_or_null("white_stars")
	if base == null:
		base = Sprite.new()
		base.name = "white_base"
		base.texture = load("res://_resources/card_design/white/card_white.png")
		base.centered = false
		base.position = CARD_POSITION
		base.scale = CARD_SIZE / base.texture.get_size()
		base.material = get_border_material()
		card_design.add_child(base)
		card_design.move_child(base, card_design.get_node("background_texture").get_index() + 1)
		stars = Node2D.new()
		stars.name = "white_stars"
		card_design.add_child(stars)
		card_design.move_child(stars, card_design.get_node("card_frame").get_index() + 1)
		stars.connect("draw", self, "_draw_stars", [stars])
	base.show()
	stars.set_meta("level", int(CardList.card_list[card_id].level))
	stars.update()
	stars.show()
	
	#Artwork, any size
	artwork.position = ART_CENTER
	artwork.scale = Vector2(ART_SIZE, ART_SIZE) / artwork.texture.get_size()
	artwork.material = get_art_material(card_id)
	
	#Texts
	var name_font : DynamicFont = get_text_font("KaiseiDecol-Medium.ttf", NAME_FONT_SIZE, 0)
	set_text_style(card_name, name_font)
	var name_width : float = name_font.get_string_size(card_name.text).x * TEXT_SCALE
	card_name.rect_scale = Vector2(TEXT_SCALE * min(1.0, NAME_WIDTH / max(1.0, name_width)), TEXT_SCALE)
	card_name.rect_position = Vector2(NAME_LEFT, NAME_BASELINE - name_font.get_ascent() * TEXT_SCALE)
	
	var stats_font : DynamicFont = get_text_font("PathwayGothicOne-Regular.ttf", STATS_FONT_SIZE, 1)
	var stats_origin : Vector2 = features.position + features.get_node("atk_def").position
	for stat in [[atk, ATK_BASELINE], [def, DEF_BASELINE]]:
		var label : Label = stat[0]
		set_text_style(label, stats_font)
		label.rect_scale = Vector2(TEXT_SCALE, TEXT_SCALE)
		label.rect_size = Vector2(160, stats_font.get_height())
		label.rect_position = Vector2(STATS_RIGHT - 160 * TEXT_SCALE, stat[1] - stats_font.get_ascent() * TEXT_SCALE) - stats_origin

func restore_design(card_design : Node):
	card_design.set_meta("white_on", false)
	card_design.get_node("white_base").hide()
	card_design.get_node("white_stars").hide()
	for node in get_replaced_nodes(card_design):
		node.show()
	
	#The material was already set by AltCards.apply_design
	var artwork : Sprite = card_design.get_node("artwork")
	var saved_art : Array = card_design.get_meta("white_saved_art")
	artwork.position = saved_art[0]
	artwork.scale = saved_art[1]
	
	var card_name : Label = card_design.get_node("card_name")
	for label in [card_name, card_design.get_node("monster_features/atk_def/atk"), card_design.get_node("monster_features/atk_def/def")]:
		var saved : Array = label.get_meta("white_saved")
		#an alternate or overframe already put its golden font on the name
		if label != card_name or not (card_design.get_meta("alt_on", false) or card_design.get_meta("of_on", false)):
			label.add_font_override("font", saved[0])
		label.rect_position = saved[1]
		label.rect_size = saved[2]
		#the name's horizontal scale was just set for the new card by update_card_information
		label.rect_scale = Vector2(label.rect_scale.x if label == card_name else saved[3].x, saved[3].y)

func get_replaced_nodes(card_design : Node) -> Array:
	var nodes : Array = []
	for path in ["background_texture", "card_frame", "attribute", "monster_features/level", "monster_features/level_xyz"]:
		if card_design.has_node(path):
			nodes.append(card_design.get_node(path))
	return nodes

func set_text_style(label : Label, font : Font):
	label.add_font_override("font", font)
	label.add_color_override("font_color", INK)

var _star_texture : Texture
#One black star for each level of the card
func _draw_stars(stars : Node2D):
	if _star_texture == null:
		_star_texture = load("res://_resources/card_design/white/star_black.png")
	var level : int = stars.get_meta("level")
	var gap : float = min(STAR_GAP, (NAME_WIDTH - STAR_SIZE) / max(1, level - 1)) #12 stars are a bit closer
	for i in range(level):
		var center : Vector2 = STARS_RIGHT - Vector2(i * gap, 0)
		stars.draw_texture_rect(_star_texture, Rect2(center - Vector2(STAR_SIZE, STAR_SIZE) / 2, Vector2(STAR_SIZE, STAR_SIZE)), false)

var _fonts : Dictionary = {}
func get_text_font(file_name : String, size : int, outline : int) -> DynamicFont:
	if not _fonts.has(file_name):
		var font : DynamicFont = DynamicFont.new()
		font.font_data = load("res://_resources/fonts/" + file_name)
		font.size = size
		font.outline_size = outline
		font.outline_color = INK
		font.use_mipmaps = true
		font.use_filter = true
		_fonts[file_name] = font
	return _fonts[file_name]

#THE FOIL: the same flowing rainbow and line of light as the alternates (FOIL_* in alt_cards.gd), see-through
#over the drawing, plus glitter. The border stays black, with glitter and a hint of the rainbow.
const FOIL_SHADER_CODE = """
shader_type canvas_item;

uniform sampler2D rainbow; //AltCards.FOIL_COLORS as a 1 pixel tall texture
uniform bool is_artwork = true; //true for the artwork, false for the white card (its border)
uniform vec2 sprite_corner; //top left corner of the sprite on the card, so the foil lines up between sprites
uniform vec2 sprite_size;
uniform float mask_radius = 0.0; //above 0 cuts the art into a circle (the round summon art on card_node)
uniform float ink_strength = 0.0; //manga filter, 0 for pictures that are already black and white
uniform float darkest_tone = 0.0; //tones of the picture that become black and white
uniform float brightest_tone = 1.0;
uniform float rainbow_strength = 0.6;
uniform float glitter_strength = 1.0;
uniform float flow_period = 8.0;
uniform float shine_period = 4.0;
uniform float shine_time = 1.8;

const vec2 CARD_SIZE = vec2(330.0, 482.0);
const float BORDER = 12.0;

float luminance(vec3 color) {
	return dot(color, vec3(0.299, 0.587, 0.114));
}
float random(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(random(i), random(i + vec2(1.0, 0.0)), f.x),
		mix(random(i + vec2(0.0, 1.0)), random(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec3 hue(float h) {
	return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
}
//Small dots that twinkle on their own. 'cell' is the distance between them, in card pixels
vec3 glitter(vec2 px, float cell, float dot_radius, float amount, float flow, float time, float pixel_size) {
	vec2 q = px / cell;
	vec2 id = floor(q);
	if (random(id + cell) > amount) {
		return vec3(0.0);
	}
	vec2 center = 0.25 + 0.5 * vec2(random(id + 11.0), random(id + 37.0));
	float dist = length(fract(q) - center) * cell;
	float speed = 1.0 + floor(random(id + 5.0) * 2.99);
	float twinkle = pow(0.5 + 0.5 * sin(6.2831853 * (time * speed + random(id + 91.0))), 3.0);
	//on small cards a dot is smaller than a pixel of the screen: spread it out and dim it, so it doesn't flicker or cover the drawing
	float radius = max(dot_radius, pixel_size * 0.75);
	float dimming = pow(dot_radius / radius, 1.5);
	return twinkle * dimming * smoothstep(radius, radius * 0.2, dist) * mix(vec3(1.0), hue(flow + random(id + 3.0) * 0.5), 0.6);
}

//Tone of the picture, without its colors
float grey(vec3 color) {
	return clamp((luminance(color) - darkest_tone) / (brightest_tone - darkest_tone), 0.0, 1.0);
}
//The picture blurred: a small copy of it, read in 4 places so its big pixels don't show
float blurred_tone(sampler2D picture, vec2 uv, float level, float spread) {
	return 0.25 * (grey(textureLod(picture, uv + vec2(spread, 0.0), level).rgb) + grey(textureLod(picture, uv - vec2(spread, 0.0), level).rgb)
		+ grey(textureLod(picture, uv + vec2(0.0, spread), level).rgb) + grey(textureLod(picture, uv - vec2(0.0, spread), level).rgb));
}
//Manga ink: flat tones instead of smooth shading, dark parts pushed to black and light ones to white, and
//everything that is darker than what is around it turned into a black line
float ink(sampler2D picture, vec2 uv, float tone) {
	float near = blurred_tone(picture, uv, 2.0, 5.0 / 512.0);
	float wide = blurred_tone(picture, uv, 4.0, 18.0 / 512.0);
	float flat_tone = clamp(0.5 + (tone - wide) * 1.3 + (wide - 0.5) * 0.75, 0.0, 1.0);
	float steps = flat_tone * 4.0;
	steps = (floor(steps) + smoothstep(0.30, 0.70, fract(steps))) / 4.0;
	float result = 0.55 * smoothstep(0.06, 0.92, mix(flat_tone, steps, 0.75)) + 0.45 * tone;
	result *= 1.0 - 0.75 * smoothstep(0.025, 0.12, near - tone);
	result += 0.25 * smoothstep(0.03, 0.15, tone - near) * (1.0 - result);
	return clamp(result, 0.0, 1.0);
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec2 px = sprite_corner + UV * sprite_size; //pixel of the card
	float pixel_size = max(fwidth(px.x), fwidth(px.y)); //card pixels in a pixel of the screen
	float small_card = smoothstep(2.0, 4.0, pixel_size); //1 in the deck building screen, 0 in duels and the card viewer
	float raw_lum = 0.0;
	if (is_artwork) {
		raw_lum = grey(base.rgb);
		//on small cards the ink lines are too thin to be seen and only turn the drawing grey: more contrast instead
		float inked = mix(ink(TEXTURE, UV, raw_lum), smoothstep(0.10, 0.80, raw_lum), small_card);
		base.rgb = vec3(ink_strength > 0.0 ? mix(raw_lum, inked, ink_strength) : raw_lum);
	}
	vec3 color = base.rgb;
	float lum = luminance(color);
	vec2 card_uv = px / CARD_SIZE;

	float time = TIME / flow_period;
	float flow = card_uv.x * 0.55 + card_uv.y * 0.8 - time;
	vec3 foil = textureLod(rainbow, vec2(fract(flow), 0.5), 0.0).rgb;

	//The line of light: a soft glow with a thin sharp line next to it
	float crossing = clamp(mod(TIME, shine_period) / shine_time, 0.0, 1.0);
	float shine_dist = (card_uv.y + card_uv.x * 0.6 - mix(-0.4, 2.0, crossing)) * 0.8;
	float shine = 0.55 * exp(-pow(shine_dist / 0.055, 2.0)) + 0.8 * smoothstep(0.012, 0.004, abs(shine_dist - 0.095));

	vec3 dots = glitter(px, 6.5, 1.5, 0.5, flow, time, pixel_size) + glitter(px + 17.3, 4.0, 1.0, 0.4, flow, time, pixel_size);
	dots *= glitter_strength;

	if (is_artwork) {
		//Same as the alternates: dark and smooth areas (the background) are bare foil, bright or detailed
		//ones (the monster) are "printed" on it
		vec2 d = 1.0 / sprite_size; //one card pixel
		float blurred = 0.0;
		float detail = 0.0;
		for (int i = 0; i < 8; i++) {
			float angle = float(i) * 0.785398;
			float near = grey(texture(TEXTURE, UV + vec2(cos(angle), sin(angle)) * d * 4.0).rgb);
			blurred += near;
			detail += abs(near - raw_lum);
		}
		float bare = 1.0 - smoothstep(0.30, 0.80, blurred / 8.0);
		bare *= 1.0 - 0.65 * smoothstep(0.05, 0.17, detail / 8.0);

		float flecks = smoothstep(0.62, 0.95, noise(vec2(px.x * 0.45 + px.y * 0.25, px.y * 2.1 - px.x * 0.3)));
		vec3 bare_foil = foil * (0.22 + 1.55 * lum) + color * 0.12 + flecks * (0.10 + 0.30 * foil) * (0.4 + lum);
		vec3 printed = color * mix(vec3(1.0), foil * 0.85 + 0.42, 0.36);

		//Outlines of the drawing catch the light
		float darkest = min(
			min(grey(texture(TEXTURE, UV + vec2(d.x, 0.0)).rgb), grey(texture(TEXTURE, UV - vec2(d.x, 0.0)).rgb)),
			min(grey(texture(TEXTURE, UV + vec2(0.0, d.y)).rgb), grey(texture(TEXTURE, UV - vec2(0.0, d.y)).rgb)));

		vec3 foiled = mix(printed, bare_foil, bare * 0.88);
		foiled += smoothstep(0.07, 0.35, raw_lum - darkest) * (0.20 + 0.30 * foil) * (1.0 - small_card);

		color = mix(color, foiled, rainbow_strength * (1.0 - 0.35 * small_card));
		color += shine * mix(vec3(0.42), 0.18 + 0.42 * foil, rainbow_strength) * (0.30 + 0.9 * lum);
		//less glitter on the white parts and on the black lines, so the drawing stays clear
		color += dots * 1.05 * (1.0 - 0.6 * smoothstep(0.55, 0.95, lum)) * (0.45 + 0.55 * smoothstep(0.02, 0.2, lum));

		if (mask_radius > 0.0 && distance(UV, vec2(0.5)) > mask_radius) {
			base.a = 0.0;
		}
	} else {
		float edge = min(min(px.x, CARD_SIZE.x - px.x), min(px.y, CARD_SIZE.y - px.y));
		if (edge < BORDER) {
			color += foil * 0.10 + shine * (0.3 + 0.5 * foil) + dots * 0.95;
		}
	}
	COLOR = vec4(clamp(color, 0.0, 1.0), base.a);
}
"""

var _art_materials : Dictionary = {}

#Foil and black and white filter for a card's artwork. is_summon: the round summon art of card_node
func get_art_material(card_id : String, is_summon : bool = false) -> ShaderMaterial:
	var part : String = "summon" if is_summon else "artwork"
	var key : String = card_id + part
	if not _art_materials.has(key):
		var _artwork = get_artwork(card_id) #measures its tones
		var tones : Dictionary = _tones_cache[card_id]
		var material : ShaderMaterial = create_material(true)
		material.set_shader_param("ink_strength", INK_STRENGTH if tones.is_color else 0.0)
		material.set_shader_param("darkest_tone", tones.darkest)
		material.set_shader_param("brightest_tone", tones.brightest)
		material.set_shader_param("mask_radius", 0.4 if is_summon else 0.0) #same circle as the alternates
		_art_materials[key] = material
	return _art_materials[key]

#The white card itself: glitter on its black border
var _border_material : ShaderMaterial
func get_border_material() -> ShaderMaterial:
	if _border_material == null:
		_border_material = create_material(false)
	return _border_material

var _foil_shader : Shader
func create_material(is_artwork : bool) -> ShaderMaterial:
	if _foil_shader == null:
		_foil_shader = Shader.new()
		_foil_shader.code = FOIL_SHADER_CODE
	var material = ShaderMaterial.new()
	material.shader = _foil_shader
	material.set_shader_param("rainbow", AltCards.get_rainbow_texture())
	material.set_shader_param("flow_period", AltCards.FOIL_FLOW_PERIOD)
	material.set_shader_param("shine_period", AltCards.FOIL_SHINE_PERIOD)
	material.set_shader_param("shine_time", AltCards.FOIL_SHINE_TIME)
	material.set_shader_param("rainbow_strength", RAINBOW_STRENGTH)
	material.set_shader_param("glitter_strength", GLITTER_STRENGTH)
	material.set_shader_param("is_artwork", is_artwork)
	var art_corner : Vector2 = ART_CENTER - Vector2(ART_SIZE, ART_SIZE) / 2 - CARD_POSITION
	material.set_shader_param("sprite_corner", art_corner if is_artwork else Vector2(0, 0))
	material.set_shader_param("sprite_size", Vector2(ART_SIZE, ART_SIZE) if is_artwork else CARD_SIZE)
	return material
