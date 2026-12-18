extends Node3D

@onready var label_nom: Label3D = $"Labels/LabelNom"
@onready var label_prenom: Label3D = $"Labels/LabelPrenom"
@onready var label_nationalite: Label3D = $"Labels/LabelNationalite"
@onready var label_temps: Label3D = $"Labels/LabelTemps"
@onready var label_date: Label3D = $"Labels/LabelDate"
@onready var label_milieu_gauche: Label3D = $"Labels/LabelMilieuGauche"
@onready var label_milieu_droite: Label3D = $"Labels/LabelMilieuDroite"
@onready var label_bas_gauche: Label3D = $"Labels/LabelBasGauche"
@onready var label_bas_droite: Label3D = $"Labels/LabelBasDroite"

const API_URL_HORS_WEB := "https://staging-koumoul.com/data-fair/api/v1/datasets/record-monde-3x3/lines?size=10000"
const TAILLE_MAX_DEFAUT := 10000
const COLONNES_DEFAUT := {
	"prenom": "cubeur",
	"nom": "cubeur",
	"nationalite": "pays",
	"temps": "temps",
	"date": "periode",
}
const FACETTES_DEFAUT := {
	"haut_gauche": "prenom",
	"haut_centre": "nom",
	"haut_droite": "nationalite",
	"milieu_gauche": "",
	"milieu_centre": "temps",
	"milieu_droite": "",
	"bas_gauche": "",
	"bas_centre": "date",
	"bas_droite": "",
}

@export var delai_disparition: float = 0.2
@export var cooldown_apres_affichage: float = 0.2  # Temps de blocage supplémentaire après réapparition

var lignes: Array = []
var index_actuel: int = 0
var en_transition: bool = false

var _application: Dictionary = {}
var _http_request: HTTPRequest
var _http_erreur: HTTPRequest
var _callback_message = null
var _capture_notifiee: bool = false

func _ready() -> void:
	_configurer_labels()

	_http_request = HTTPRequest.new()
	# Le fetch du navigateur décompresse déjà les réponses gzip et en conserve
	# l'en-tête Content-Encoding : laisser Godot décompresser à nouveau échoue
	# (RESULT_BODY_DECOMPRESS_FAILED) quand l'API est sur la même origine.
	_http_request.accept_gzip = false
	_http_request.request_completed.connect(_on_request_completed)
	add_child(_http_request)

	_http_erreur = HTTPRequest.new()
	_http_erreur.accept_gzip = false
	add_child(_http_erreur)

	if _est_web():
		_installer_ecoute_message()
		if not _lire_application():
			return

	_charger_donnees()

func _est_web() -> bool:
	return OS.has_feature("web")

func _get_labels() -> Array[Label3D]:
	return [
		label_prenom,
		label_nom,
		label_nationalite,
		label_milieu_gauche,
		label_temps,
		label_milieu_droite,
		label_bas_gauche,
		label_date,
		label_bas_droite,
	]

func _configurer_labels() -> void:
	for lbl in _get_labels():
		if lbl == null:
			continue
		lbl.no_depth_test = true
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

# ---------------------------------------------------------------------------
# Contrat data-fair : window.APPLICATION, set-config, capture, erreurs
# ---------------------------------------------------------------------------

func _lire_application() -> bool:
	_application = _recuperer_application()
	if _application.is_empty():
		var message := "Impossible de lire window.APPLICATION : ouvrez l'application via data-fair."
		push_error(message)
		_afficher_erreur(message)
		_notifier_capture()
		return false
	print("APPLICATION data-fair reçue")
	return true

func _recuperer_application() -> Dictionary:
	if not _est_web():
		return {}
	var brut = JavaScriptBridge.eval("JSON.stringify(window.APPLICATION || null)", true)
	if brut == null:
		return {}
	var donnees = JSON.parse_string(str(brut))
	if typeof(donnees) == TYPE_DICTIONARY:
		return donnees
	return {}

func _installer_ecoute_message() -> void:
	_callback_message = JavaScriptBridge.create_callback(_on_message_js)
	var window = JavaScriptBridge.get_interface("window")
	if window != null:
		window.addEventListener("message", _callback_message)

func _on_message_js(args: Array) -> void:
	if args.is_empty() or args[0] == null:
		return
	var evenement = args[0]
	var data = evenement.data
	if data == null:
		return
	var json_iface = JavaScriptBridge.get_interface("JSON")
	if json_iface == null:
		return
	var brut = json_iface.stringify(data)
	if brut == null:
		return
	var message = JSON.parse_string(str(brut))
	if typeof(message) != TYPE_DICTIONARY or str(message.get("type", "")) != "set-config":
		return
	var configuration = message.get("content", {})
	if typeof(configuration) != TYPE_DICTIONARY:
		return
	print("Nouvelle configuration reçue (set-config)")
	_application["configuration"] = configuration
	_charger_donnees()

func _resoudre_url_api() -> String:
	if not _est_web():
		return API_URL_HORS_WEB

	var config = _application.get("configuration", {})
	if typeof(config) != TYPE_DICTIONARY:
		return ""

	var taille_max := TAILLE_MAX_DEFAUT
	var brut_taille = config.get("tailleMax", TAILLE_MAX_DEFAUT)
	if typeof(brut_taille) == TYPE_FLOAT or typeof(brut_taille) == TYPE_INT:
		taille_max = clampi(int(brut_taille), 1, 10000)

	var datasets = config.get("datasets", [])
	if typeof(datasets) != TYPE_ARRAY or datasets.is_empty():
		return ""
	var premier = datasets[0]
	if typeof(premier) != TYPE_DICTIONARY:
		return ""

	var href := str(premier.get("href", "")).strip_edges()
	href = href.trim_suffix("/")
	if href.is_empty():
		return ""
	return "%s/lines?size=%d" % [href, taille_max]

func _charger_donnees() -> void:
	if _http_request == null:
		return
	var url_api := _resoudre_url_api()
	if url_api.is_empty():
		var message := "Configuration incomplète : aucun jeu de données sélectionné."
		push_error(message)
		_afficher_erreur(message)
		_signaler_erreur(message)
		_notifier_capture()
		return

	if _http_request.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_http_request.cancel_request()

	var err := _http_request.request(url_api)
	if err != OK:
		var message := "Erreur HTTP : %s" % err
		push_error(message)
		_afficher_erreur(message)
		_signaler_erreur(message)
		_notifier_capture()

func _signaler_erreur(message: String) -> void:
	if not _est_web() or _http_erreur == null:
		return
	var href := str(_application.get("href", "")).strip_edges().trim_suffix("/")
	if href.is_empty():
		return
	if _http_erreur.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_http_erreur.cancel_request()
	var corps := JSON.stringify({"message": message})
	_http_erreur.request(href + "/error", ["Content-Type: application/json"], HTTPClient.METHOD_POST, corps)

func _notifier_capture() -> void:
	if _capture_notifiee or not _est_web():
		return
	_capture_notifiee = true
	await RenderingServer.frame_post_draw
	JavaScriptBridge.eval("if (window.triggerCapture) { window.triggerCapture(false); }", true)

func _afficher_erreur(message: String) -> void:
	for lbl in _get_labels():
		if lbl != null:
			lbl.visible = true
			lbl.text = ""
	if label_nom != null:
		label_nom.text = message

# ---------------------------------------------------------------------------
# Lecture et affichage des données
# ---------------------------------------------------------------------------

func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		var message := "Erreur API : result=%s, code=%s" % [result, response_code]
		push_error(message)
		_afficher_erreur(message)
		_signaler_erreur(message)
		_notifier_capture()
		return

	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK:
		var message := "Erreur de lecture JSON"
		push_error(message)
		_afficher_erreur(message)
		_signaler_erreur(message)
		_notifier_capture()
		return

	var root = json.get_data()
	lignes = root.get("results", []) if typeof(root) == TYPE_DICTIONARY else []
	if lignes.is_empty():
		var message := "Le jeu de données configuré est vide."
		push_warning(message)
		_afficher_erreur(message)
		_notifier_capture()
		return

	var index_demande := _lire_index_depuis_url()
	if index_demande >= 0 and index_demande < lignes.size():
		index_actuel = index_demande
	else:
		index_actuel = lignes.size() - 1
	_afficher_cubeur(index_actuel)
	_notifier_capture()

func _lire_index_depuis_url() -> int:
	if not _est_web():
		return -1
	var brut = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('cubeur')", true)
	if brut == null:
		return -1
	var texte := str(brut).strip_edges()
	if texte.is_empty() or not texte.is_valid_int():
		return -1
	return int(texte)

func _synchroniser_etat_url(index: int) -> void:
	if not _est_web():
		return
	var js := """
	(function() {
		var url = new URL(window.location.href);
		url.searchParams.set('cubeur', '%d');
		history.replaceState(null, '', url);
		if (window.parent && window.parent !== window) {
			window.parent.postMessage({ viframe: true, queryParams: { cubeur: '%d' } }, '*');
		}
	})();
	""" % [index, index]
	JavaScriptBridge.eval(js, true)

func _unhandled_input(event: InputEvent) -> void:
	if lignes.is_empty() or en_transition:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_RIGHT or event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			index_actuel = (index_actuel + 1) % lignes.size()
			_afficher_cubeur(index_actuel)
			_masquer_temporairement()
		elif event.keycode == KEY_LEFT:
			index_actuel = (index_actuel - 1 + lignes.size()) % lignes.size()
			_afficher_cubeur(index_actuel)
			_masquer_temporairement()

func _masquer_temporairement() -> void:
	en_transition = true

	# 1. Masquer les labels
	for lbl in _get_labels():
		if lbl != null:
			lbl.visible = false

	# Attendre le délai où ils sont cachés
	await get_tree().create_timer(delai_disparition).timeout

	# 2. Réafficher les labels
	for lbl in _get_labels():
		if lbl != null:
			lbl.visible = true

	# 3. Garder les inputs bloqués un peu plus longtemps si nécessaire
	if cooldown_apres_affichage > 0.0:
		await get_tree().create_timer(cooldown_apres_affichage).timeout

	en_transition = false

func _configuration() -> Dictionary:
	var config = _application.get("configuration", {})
	if typeof(config) == TYPE_DICTIONARY:
		return config
	return {}

func _colonne_config(cle: String) -> String:
	var config := _configuration()
	var colonnes = config.get("colonnes", {})
	if typeof(colonnes) == TYPE_DICTIONARY and colonnes.has(cle):
		var valeur = colonnes.get(cle)
		if typeof(valeur) == TYPE_STRING or typeof(valeur) == TYPE_STRING_NAME:
			return str(valeur).strip_edges()
		return ""
	return str(COLONNES_DEFAUT.get(cle, ""))

func _lire_valeur(record: Dictionary, colonne: String) -> Variant:
	if colonne.is_empty():
		return null
	if record.has(colonne):
		return record[colonne]
	if colonne.to_lower() == "periode" and record.has("Période"):
		return record["Période"]
	var cible := colonne.to_lower()
	for cle in record.keys():
		if str(cle).to_lower() == cible:
			return record[cle]
	return null

func _facette_config(cle: String) -> String:
	var config := _configuration()
	var facettes = config.get("facettes", {})
	if typeof(facettes) == TYPE_DICTIONARY and facettes.has(cle):
		var valeur = facettes.get(cle)
		if typeof(valeur) == TYPE_STRING or typeof(valeur) == TYPE_STRING_NAME:
			return str(valeur).strip_edges()
		return ""
	return str(FACETTES_DEFAUT.get(cle, ""))

func _valeur_facette(record: Dictionary, expression: String, roles: Dictionary) -> String:
	if expression.is_empty():
		return ""
	if roles.has(expression):
		return str(roles[expression])
	return _texte_valeur(_lire_valeur(record, expression))

func _texte_valeur(valeur: Variant) -> String:
	if valeur == null:
		return ""
	if typeof(valeur) == TYPE_FLOAT or typeof(valeur) == TYPE_INT:
		var f := float(valeur)
		if is_equal_approx(f, floor(f)):
			return str(int(f))
		return str(f)
	return str(valeur).strip_edges()

func _formater_periode(valeur: Variant) -> String:
	if valeur == null:
		return ""
	if typeof(valeur) == TYPE_FLOAT or typeof(valeur) == TYPE_INT:
		var f := float(valeur)
		if is_equal_approx(f, floor(f)):
			return str(int(f))
		return str(f)

	var texte := str(valeur).strip_edges()
	if texte.ends_with(".0"):
		return texte.substr(0, texte.length() - 2)
	return texte

func _afficher_cubeur(index: int) -> void:
	if index < 0 or index >= lignes.size():
		return

	var record = lignes[index]
	if typeof(record) != TYPE_DICTIONARY:
		return

	var colonne_prenom := _colonne_config("prenom")
	var colonne_nom := _colonne_config("nom")
	var colonne_nationalite := _colonne_config("nationalite")
	var colonne_temps := _colonne_config("temps")
	var colonne_date := _colonne_config("date")

	var prenom := ""
	var nom := ""
	if not colonne_prenom.is_empty() and colonne_prenom == colonne_nom:
		# Une seule colonne pour prénom et nom : on découpe le nom complet sur les espaces.
		var cubeur_complet := _texte_valeur(_lire_valeur(record, colonne_prenom))
		var parties := cubeur_complet.split(" ", false)
		prenom = parties[0] if parties.size() >= 1 else ""
		nom = " ".join(parties.slice(1)) if parties.size() >= 2 else cubeur_complet
	else:
		prenom = _texte_valeur(_lire_valeur(record, colonne_prenom))
		nom = _texte_valeur(_lire_valeur(record, colonne_nom))

	var nationalite := _texte_valeur(_lire_valeur(record, colonne_nationalite))
	var temps := _texte_valeur(_lire_valeur(record, colonne_temps))
	var date_realisation := _formater_periode(_lire_valeur(record, colonne_date))
	var cubeur_affiche := (prenom + " " + nom).strip_edges()

	print("[%d/%d] %s — %s (%s) | %s" % [index + 1, lignes.size(), cubeur_affiche, temps, date_realisation, nationalite])

	var roles := {
		"prenom": prenom,
		"nom": nom,
		"nationalite": nationalite,
		"temps": temps,
		"date": date_realisation,
	}
	var labels_par_position := {
		"haut_gauche": label_prenom,
		"haut_centre": label_nom,
		"haut_droite": label_nationalite,
		"milieu_gauche": label_milieu_gauche,
		"milieu_centre": label_temps,
		"milieu_droite": label_milieu_droite,
		"bas_gauche": label_bas_gauche,
		"bas_centre": label_date,
		"bas_droite": label_bas_droite,
	}
	for position in labels_par_position:
		var lbl: Label3D = labels_par_position[position]
		if lbl != null:
			lbl.text = _valeur_facette(record, _facette_config(position), roles)

	_synchroniser_etat_url(index)
