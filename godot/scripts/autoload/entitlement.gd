extends Node
## The coffee unlock: the cached purchase, the weekend clock and a duck-typed billing backend (the Android
## plugin's "RiftBilling" singleton, or a fake in tests). The unlock lives in its own file, never in the save.
## Backend contract: startConnection(), queryProduct(id), purchase(id), queryOwned(); signals connected(),
## disconnected(), product(id, price), owned(ids) (PURCHASED only), owned_failed(code),
## purchase_result(code, message) with code 0 ok, 1 cancelled, 7 already owned, other error.

signal changed

const PRODUCT := "coffee_unlock"
const CACHE := "user://entitlement.cfg"

var cache_path := CACHE                  # tests point this elsewhere before the node enters the tree
var _cached := false                     # the last successful answer from Play, kept on disk
var clock_override: Dictionary = {}      # tests: a datetime dict ({"weekday": n}) in place of the phone clock
var _dev := false                        # debug-build toggle, this run only
var _price := ""
var _connected := false
var _backend: Object = null
var last_result := ""                    # the last purchase outcome worth telling: "pending", "failed" or "" (cancelled, done)

func _ready() -> void:
	_load_cache()
	if _backend == null and Engine.has_singleton("RiftBilling"):
		attach(Engine.get_singleton("RiftBilling"))

func unlocked() -> bool:
	return _cached or _dev

func weekend_now() -> bool:
	return Access.is_weekend(clock_override if not clock_override.is_empty() else Time.get_datetime_dict_from_system())

## A billing backend is attached (the Play build); false for a sideloaded APK or the desktop.
func has_store() -> bool:
	return _backend != null

func store_ready() -> bool:
	return _backend != null and _connected

func price_text() -> String:
	return _price

func buy() -> void:
	if not store_ready(): return
	last_result = ""
	_backend.purchase(PRODUCT)

func restore() -> void:
	if store_ready(): _backend.queryOwned()

func attach(backend: Object) -> void:
	_backend = backend
	_connected = false
	if backend == null: return
	backend.connect("connected", _on_connected)
	backend.connect("disconnected", _on_disconnected)
	backend.connect("product", _on_product)
	backend.connect("owned", _on_owned)
	backend.connect("owned_failed", _on_owned_failed)
	backend.connect("purchase_result", _on_purchase_result)
	backend.startConnection()

func dev_on() -> bool:
	return _dev

func set_dev_unlock(on: bool) -> void:
	if not OS.is_debug_build(): return
	var was := unlocked()
	_dev = on
	if unlocked() != was: changed.emit()

func _on_connected() -> void:
	_connected = true
	_backend.queryProduct(PRODUCT)
	_backend.queryOwned()
	changed.emit()

func _on_disconnected() -> void:
	_connected = false
	changed.emit()

func _on_product(id: String, price: String) -> void:
	if id != PRODUCT or price == _price: return
	_price = price
	changed.emit()

## A successful answer is the truth: it unlocks, or (a refund) relocks.
func _on_owned(ids: PackedStringArray) -> void:
	_set_cached(PRODUCT in ids)

## A failed or offline query says nothing: the cached unlock stays.
func _on_owned_failed(_code: int) -> void:
	pass

## Only a PURCHASED product unlocks, and that arrives through owned(); success or already-owned asks again.
func _on_purchase_result(code: int, message: String) -> void:
	var was := last_result
	if message == "pending": last_result = "pending"
	elif code == 0 or code == 1 or code == 7: last_result = ""        # done (owned() follows), cancelled, already owned
	else: last_result = "failed"
	if (code == 0 or code == 7) and _backend != null: _backend.queryOwned()
	if last_result != was: changed.emit()

func _set_cached(on: bool) -> void:
	if on == _cached: return
	var was := unlocked()
	_cached = on
	_save_cache()
	if unlocked() != was: changed.emit()

func _load_cache() -> void:
	var cf := ConfigFile.new()
	if cf.load(cache_path) == OK:
		_cached = bool(cf.get_value("entitlement", PRODUCT, false))

func _save_cache() -> void:
	var cf := ConfigFile.new()
	cf.set_value("entitlement", PRODUCT, _cached)
	cf.save(cache_path)
