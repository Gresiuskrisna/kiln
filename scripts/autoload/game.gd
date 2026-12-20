extends Node
## Global game state: inventory, flags, notes, objectives, save/load, scene fades.

signal item_changed(id: String)
signal objective_changed(text: String)
signal toast(text: String, icon: String)
signal subtitle(text: String, seconds: float)
signal note_opened(id: String)
signal noise(pos: Vector3, radius: float)

const SAVE_PATH := "user://save.json"
const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"

const ITEMS := {
	"camera": {"name": "Kamera Laras", "icon": "camera",
		"desc": "Handycam milik Laras. Mode malamnya bisa melihat dalam gelap tanpa cahaya, selama baterainya masih ada."},
	"battery": {"name": "Baterai", "icon": "battery",
		"desc": "Baterai cadangan untuk senter dan kamera. Ketuk GUNAKAN untuk mengganti baterai sekarang."},
	"key_melati": {"name": "Kunci Melati", "icon": "key_melati",
		"desc": "Kunci kuningan berukir bunga melati. Membuka pintu dengan ukiran yang sama."},
	"key_kamboja": {"name": "Kunci Kamboja", "icon": "key_kamboja",
		"desc": "Kunci perunggu berukir bunga kamboja. Bunga yang biasa tumbuh di kuburan."},
	"key_kenanga": {"name": "Kunci Kenanga", "icon": "key_kenanga",
		"desc": "Kunci kehijauan berukir bunga kenanga. Berlumut, dingin, dan basah."},
	"crank": {"name": "Engkol Besi", "icon": "crank",
		"desc": "Gagang engkol berkarat. Sepertinya cocok untuk lubang di plafon gudang lantai atas."},
	"bedong": {"name": "Bedong Bayi", "icon": "bedong",
		"desc": "Kain bedong bermotif batik yang sudah pudar. Terasa jauh lebih berat dari seharusnya."},
	"key_tungku": {"name": "Kunci Tungku", "icon": "key_tungku",
		"desc": "Kunci besi besar yang berbau abu. Untuk pintu ruang tungku di bawah tanah."},
}

const NOTES := {
	"laras_log": {"title": "Rekaman Kamera Laras", "font": "type", "text": """[REKAMAN — MALAM JUMAT, 01:47]

"Halo semuanya, balik lagi di Uji Nyali bareng Laras! Malam ini aku di rumah keluarga Wiryodiningrat. Kata warga, rumah ini kosong sejak 1932, dan tiap malam Jumat ada yang ketawa dari loteng."

[02:31]
"...tadi ada yang lewat di tangga. Hitam semua, kayak habis kebakar. Rambutnya panjang banget, sampai pinggang. Matanya putih... nyala."

[02:40]
"Dia senyum ke aku. Giginya kecil-kecil, runcing, banyak banget."

[02:58]
"Kak Raka, kalau Kakak nonton ini, aku nggak becanda. Pintunya nggak bisa dibuka. Dia nanya terus, Kak. Pelan banget, di kupingku...

'Mana anakku?'"

[REKAMAN TERPUTUS]"""},
	"family_photo": {"title": "Foto Keluarga, 1931", "font": "serif", "text": """Foto hitam-putih dalam bingkai perak yang menghitam. Di baliknya ada tulisan tangan yang rapi:

"Keluarga R.M. Wiryodiningrat — Pabrik Genteng Wiryo, Magelang, 1931.
Berdiri: Ndoro Putri Sasmita dan putranya, Raden Darsono.
Di belakang: para abdi dalem."

Di barisan belakang, wajah seorang gadis berkebaya putih digores berulang kali sampai kertasnya sobek."""},
	"nyonya_diary_1": {"title": "Buku Harian Ndoro Putri (I)", "font": "serif", "text": """12 Maret 1932

Darsono mencoreng nama keluarga ini.

Gadis abdi itu, Sumirah, perutnya sudah membesar, dan seisi dapur sudah berbisik-bisik.

Keluarga Wiryodiningrat tidak akan menimang cucu dari seorang babu.

Aku sudah bicara dengan Pak Karto. Mulai malam ini gadis itu dikunci di gudang bawah sampai urusannya selesai.

Kunci gudang kutitipkan pada Mbok Darmi di gandhok. Hanya dia yang boleh mengantar makan gadis itu, sekali sehari. Darmi tahu apa akibatnya kalau mulutnya bicara."""},
	"darmi_note": {"title": "Pesan Mbok Darmi", "font": "serif", "text": """Buat siapa saja yang masih bekerja di rumah ini:

— Jangan turun ke gudang bawah setelah magrib.

— Kalau tercium bau melati padahal tidak ada bunga, jangan menoleh.

— Kalau dia tertawa dan suaranya terdengar JAUH, lari. Itu tandanya dia sudah dekat. Kalau tawanya terdengar dekat, dia masih jauh.

— Dia tidak suka cahaya. Cahaya justru membuatnya melihatmu.

— Kalau dia datang, sembunyi di lemari. Jangan keluar sampai senandungnya hilang.

Gusti, ampuni kami semua.
— Darmi"""},
	"darsono_letter": {"title": "Surat untuk Mirah", "font": "serif", "text": """Mirah,

Tunggu aku. Aku akan bicara dengan Ibu, apa pun yang terjadi.

Setelah anak kita lahir, kita pergi ke Batavia. Aku sudah menabung cukup untuk kita bertiga.

Simpan kalung melati ini. Jangan pernah kau lepas. Kalau kau takut, nyanyikan lagu yang biasa kau senandungkan di dapur. Aku akan dengar.

— D."""},
	"nyonya_diary_2": {"title": "Buku Harian Ndoro Putri (II)", "font": "serif", "text": """3 April 1932

Bayinya lahir tengah malam di gudang bawah. Perempuan itu kehabisan darah sebelum subuh. Bayinya tidak menangis. Tidak sekali pun.

Kuperintahkan Pak Karto membawa semuanya ke tungku di bawah rumah. Semuanya.

Darsono kukirim ke Batavia pagi ini. Ia tidak boleh tahu.

Hanya bedong itu yang tidak sanggup kubakar. Kusimpan di boks bayi dan kamarnya kukunci. Kunci kenanga kulempar ke gudang bawah tanah, biar membusuk bersama yang lain.

Setiap malam aku mendengar seseorang bersenandung di kamar bayi."""},
	"cell_scratch": {"title": "Goresan di Dinding", "font": "serif", "text": """Huruf-huruf digores dalam di dinding bata, seperti dengan kuku:

ANAKKU
DI MANA ANAKKU
AKU DENGAR DIA MENANGIS DI ATAS
KEMBALIKAN

Di bawahnya, setangkai melati kering terselip di celah bata."""},
	"dukun_note": {"title": "Catatan Mbah Wongso", "font": "serif", "text": """Untuk Den Darsono, yang memanggilku terlambat.

Arwah perempuan yang mati bersama anaknya tidak akan pergi sebelum ia menemukan anaknya kembali. Ia akan terus mencari. Siapa pun yang ada di rumah ini ia kira menyembunyikan bayinya.

Satukan yang tersisa dari si bayi dengan abu ibunya di tungku itu. Hanya itu jalannya.

Kunci tungku dibawa ibumu ke loteng, ke tempat yang tak pernah dinaiki siapa pun. Tangganya hanya bisa diturunkan dengan engkol yang ia simpan di kamarnya.

Jangan bawa cahaya terlalu terang. Jangan berlari kalau tidak perlu. Dia mendengar."""},
	"newspaper": {"title": "Kliping Koran, 1932", "font": "serif", "text": """WARTA KEDOE — 20 April 1932

KELUARGA PENGUSAHA GENTENG PINDAH MENDADAK

Keluarga R.M. Wiryodiningrat, pemilik Pabrik Genteng Wiryo, dikabarkan pindah ke Batavia pekan lalu tanpa pemberitahuan. Rumah besar mereka di tepi kota kini dibiarkan kosong.

Seorang abdi bernama Sumirah (19 tahun) dilaporkan hilang sejak awal bulan. Pihak keluarga menolak memberi keterangan.

Warga sekitar mengaku mendengar suara perempuan bersenandung dan tertawa dari rumah itu, terutama pada malam Jumat."""},
	"mirah_letter": {"title": "Surat Mirah untuk Simbok", "font": "serif", "text": """Simbok yang Mirah sayangi,

Maaf Mirah belum bisa pulang waktu panen. Ndoro Putri tidak memberi izin.

Mbok, Mirah sedang mengandung. Jangan marah dulu. Bapaknya orang baik. Den Darsono sudah janji, setelah anak ini lahir kami pergi ke Batavia, bertiga.

Tapi orang dapur sudah berbisik-bisik. Ndoro Putri tidak mau lagi melihat muka Mirah. Tadi malam ada yang mengunci pintu kamar ini dari luar.

Kalau surat ini sampai, tolong suruh Kang Parman menjemput Mirah.

Mirah takut, Mbok.

(Suratnya tidak pernah dikirim. Perangkonya masih utuh, belum dicap.)"""},
	"darmi_note_2": {"title": "Pengakuan Mbok Darmi", "font": "serif", "text": """Gusti, ampuni hamba.

Hamba yang mengantar nasi ke gudang bawah setiap malam. Hamba dengar dia menangis, memanggil-manggil Den Darsono. Hamba tidak berani membuka pintunya.

Malam itu hamba dengar bayinya lahir. Lalu sunyi.

Kunci gudang itu tidak sanggup lagi hamba pegang. Hamba taruh di kamar Mirah, di meja tempat dia biasa menulis surat untuk simboknya.

Setiap malam Jumat hamba taruh melati di sana. Kalau gandhok wangi melati, dia sedang pulang ke kamarnya.

Radio tua itu hamba nyalakan terus. Dia tidak pernah masuk kalau radionya bersuara.
— Darmi"""},
	"laras_last": {"title": "Pesan Terakhir Laras", "font": "type", "text": """(ditulis di balik struk minimarket)

Kak Raka,

HP-ku mati. Aku nulis pakai pensil alis, maaf jelek.

Dia nggak jahat, Kak. Dia cuma nyari bayinya.

Tadi aku sembunyi di lemari waktu dia lewat. Dia berhenti lama banget di depan pintu lemari, terus nyanyi pelan... kayak nina bobo.

Ada bedong bayi di kamar yang dikunci. Kuncinya di ruang bawah tanah, aku nggak berani turun.

Kalau Kakak nemu ini: bawa bedongnya ke tungku. Aku yakin itu yang dia mau.

Aku takut. Aku mau pulang.
— Laras"""},
}

const INSPECT := {
	"bathtub": "Bak mandinya penuh air hitam. Di permukaannya mengambang helaian rambut panjang.",
	"painting_family": "Lukisan keluarga Wiryodiningrat. Wajah salah satu dari mereka digores habis.",
	"painting_woman": "Perempuan berbaju putih. Rambutnya menutupi wajah. Dia tidak ada di foto keluarga mana pun.",
	"kiln": "Tungku bata raksasa. Mulutnya menganga gelap, penuh abu. Udaranya hangat, padahal tungku ini sudah mati puluhan tahun.",
	"well": "Sumur tua. Dari kedalamannya tercium bau melati.",
	"piano": "Piano tua. Debunya tebal, kecuali di atas tuts nada rendah. Seperti baru saja dimainkan.",
	"gramophone": "Gramofon. Label piringannya sudah pudar: \"Nina Bobo\".",
	"front_door": "Terkunci. Seseorang... menguncinya dari luar?",
	"vanity": "Cermin rias. Bayanganmu bergerak sedikit terlambat.",
	"sesajen": "Sesajen: kembang tujuh rupa, kemenyan, dan lilin yang masih menyala. Siapa yang menaruhnya di sini?",
	"pawon": "Tungku dapur. Abunya dingin, tapi ada jejak kaki kecil di atasnya.",
	"laras_bag": "Ransel Laras. Tripod mini, powerbank kosong, dan sekantong melati segar.",
	"mannequin": "Manekin berkebaya putih. Untuk sesaat kamu yakin ia menoleh.",
	"gong": "Gong tua. Saat kamu menyentuhnya, ia bergetar sendiri.",
	"crib_empty": "Boks bayi yang kosong. Kasurnya masih hangat.",
	"rocking_chair": "Kursi goyang. Masih bergoyang pelan, padahal tidak ada angin.",
	"back_door": "Pintu belakang dapur. Terkunci rapat dan tidak ada lubang kuncinya dari dalam.",
	"gate": "Gerbang depan. Kamu yakin sudah menutupnya tadi...",
	"generator": "Mesin diesel tua. Tangki solarnya sudah lama kering.",
	"bed_sheet": "Perabot ditutupi kain putih. Di bawahnya, bentuknya seperti seseorang yang duduk.",
	"keris": "Keris-keris pusaka di dalam lemari kaca. Satu tempatnya kosong.",
	"pawon_g": "Tungku pawon masih menyala. Di atasnya ada kendil berisi bubur bayi, masih hangat.",
	"barred_door": "Pintu belakang gandhok. Dipalang papan dan dipaku dari luar. Di kayunya ada bekas cakaran kuku.",
	"ayunan_mirah": "Ayunan bayi dari kayu, dibuat dengan tangan. Kasurnya masih baru, belum pernah dipakai.",
	"sesajen_mirah": "Sesajen di samping ranjang Mirah. Melatinya segar dan lilinnya baru dinyalakan.",
	"kebaya_mirah": "Kebaya putih jahitan tangan, dilonggarkan di bagian perut. Di sakunya ada kuntum melati kering.",
	"gabah": "Karung-karung gabah yang sudah membusuk. Sesuatu di dalamnya bergerak... lalu diam.",
}

const TIPS := [
	"Senter membuatmu mudah terlihat. Matikan saat dia mendekat.",
	"Mode malam kamera tidak memancarkan cahaya, tapi menguras baterai lebih cepat.",
	"Berlari itu berisik. Berjongkok membuat langkahmu hampir tak terdengar.",
	"Bersembunyilah di lemari atau kolong ranjang, tapi jangan sampai dia melihatmu masuk.",
	"Kalau tawanya terdengar jauh... dia justru dekat.",
	"Radio tua menyimpan permainanmu. Dia tidak pernah masuk ke ruangan yang ada radionya.",
	"Detak jantungmu makin cepat saat dia dekat. Dengarkan baik-baik.",
	"Pintu berukir bunga hanya terbuka dengan kunci berukir bunga yang sama.",
	"Pintu menghalangi pandangannya. Tutup pintu di belakangmu saat dikejar.",
]

var state := {}
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	new_state()
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color.BLACK
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.modulate.a = 0.0
	_fade_layer.add_child(_fade_rect)


func new_state() -> void:
	state = {
		"items": {}, "picked": {}, "unlocked": {}, "notes": [], "flags": {},
		"player": {}, "battery": 100.0, "time": 0.0, "deaths": 0, "version": 1,
	}


# ------------------------------------------------------------------ inventory
func has_item(id: String) -> bool:
	return int(state["items"].get(id, 0)) > 0


func item_count(id: String) -> int:
	return int(state["items"].get(id, 0))


func add_item(id: String, n := 1) -> void:
	state["items"][id] = item_count(id) + n
	item_changed.emit(id)
	objective_changed.emit(objective())


func remove_item(id: String, n := 1) -> void:
	state["items"][id] = maxi(0, item_count(id) - n)
	if state["items"][id] == 0:
		state["items"].erase(id)
	item_changed.emit(id)
	objective_changed.emit(objective())


func item_list() -> Array:
	var out := []
	for id in ["camera", "key_melati", "key_kamboja", "key_kenanga", "crank", "bedong", "key_tungku", "battery"]:
		if has_item(id):
			out.append(id)
	return out


func mark_picked(pid: String) -> void:
	state["picked"][pid] = true


func is_picked(pid: String) -> bool:
	return state["picked"].has(pid)


func unlock(door_id: String) -> void:
	state["unlocked"][door_id] = true


func is_unlocked(door_id: String) -> bool:
	return state["unlocked"].has(door_id)


func flag(name: String) -> bool:
	return bool(state["flags"].get(name, false))


func set_flag(name: String, v := true) -> void:
	state["flags"][name] = v
	objective_changed.emit(objective())


func read_note(id: String) -> void:
	if not (id in state["notes"]):
		state["notes"].append(id)
	note_opened.emit(id)


func has_note(id: String) -> bool:
	return id in state["notes"]


func notes_found() -> int:
	return state["notes"].size()


# ------------------------------------------------------------------ objective
func objective() -> String:
	if flag("ending"):
		return ""
	if flag("finale_done"):
		return "Keluar lewat pintu belakang dapur. Cari Laras di halaman belakang."
	if not flag("entered"):
		return "Masuk ke rumah. Cari Laras."
	if not has_item("camera"):
		return "Cari jejak Laras di aula depan."
	if not has_item("key_melati"):
		return "Pintu depan terkunci dari luar. Cari kunci di ruang makan, sebelah kanan aula depan."
	if not has_item("key_kamboja"):
		if has_note("darmi_note_2"):
			return "Kunci gudang ada di kamar Mirah, di gandhok."
		if has_note("nyonya_diary_1"):
			return "Kunci gudang dititipkan pada Mbok Darmi. Cari di gandhok, lewat pintu di ujung barat lorong bawah."
		return "Kunci Melati membuka pintu berukir melati. Coba perpustakaan di lorong bawah."
	if not has_item("key_kenanga"):
		return "Kunci Kamboja membuka gudang di lantai bawah. Ada tangga ke ruang bawah tanah."
	if not has_item("bedong"):
		return "Kamar bayi di lantai atas terkunci dengan ukiran kenanga."
	if not has_item("crank"):
		return "Kunci tungku ada di loteng. Cari engkol di kamar Ndoro Putri (lantai atas)."
	if not has_item("key_tungku"):
		return "Turunkan tangga loteng di gudang lantai atas, lalu cari kunci tungku."
	return "Bawa bedong ke tungku di ruang bawah tanah."


## Something audible happened at pos; the ghost may come to check.
func make_noise(pos: Vector3, radius: float) -> void:
	noise.emit(pos, radius)


# ------------------------------------------------------------------ battery
func use_battery() -> bool:
	if not has_item("battery"):
		return false
	remove_item("battery")
	state["battery"] = 100.0
	Audio.play("battery_insert", -4.0)
	toast.emit("Baterai diganti", "battery")
	return true


# ------------------------------------------------------------------ save
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game(player_data: Dictionary) -> void:
	state["player"] = player_data
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(state))
		f.close()


func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return false
	new_state()
	for k in data.keys():
		state[k] = data[k]
	# JSON turns ints into floats; normalise counts.
	for k in state["items"].keys():
		state["items"][k] = int(state["items"][k])
	return true


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


# ------------------------------------------------------------------ flow
func start_new_game() -> void:
	new_state()
	delete_save()
	goto(GAME_SCENE)


func continue_game() -> void:
	if load_game():
		goto(GAME_SCENE)
	else:
		start_new_game()


func goto(scene: String, fade := 0.7) -> void:
	if busy:
		return
	busy = true
	get_tree().paused = false
	var tw := create_tween()
	tw.tween_property(_fade_rect, "modulate:a", 1.0, fade)
	await tw.finished
	Audio.stop_layers(0.3)
	get_tree().change_scene_to_file(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	busy = false
	fade_in(fade)


func fade_in(t := 0.7) -> void:
	var tw := create_tween()
	tw.tween_property(_fade_rect, "modulate:a", 0.0, t)


func fade_out(t := 0.7) -> Tween:
	var tw := create_tween()
	tw.tween_property(_fade_rect, "modulate:a", 1.0, t)
	return tw


func set_fade(a: float) -> void:
	_fade_rect.modulate.a = a


func random_tip() -> String:
	return TIPS[randi() % TIPS.size()]
