extends Control

const CHARACTER_SELECT := "res://scenes/ui/character_select.tscn"
const GAME := "res://scenes/game/main.tscn"

@onready var currency_label: Label = $Center/Card/Menu/CurrencyLabel
@onready var play_button: Button = $Center/Card/Menu/PlayButton
@onready var shop_button: Button = $Center/Card/Menu/ShopButton
@onready var quit_button: Button = $Center/Card/Menu/QuitButton

func _ready() -> void:
	get_tree().paused = false
	play_button.pressed.connect(_new_game)
	shop_button.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/ui/shop.tscn"))
	quit_button.pressed.connect(func(): get_tree().quit())
	MetaProgress.currency_changed.connect(_update_currency)
	_update_currency(MetaProgress.currency)
	if not MetaProgress.store.error.is_empty():
		currency_label.text = MetaProgress.store.error
		play_button.disabled = true
		shop_button.disabled = true
		return
	if not MetaProgress.active.is_empty():
		var button := Button.new()
		button.text = "이어하기"
		button.pressed.connect(_continue_game)
		play_button.get_parent().add_child(button)
		play_button.get_parent().move_child(button, play_button.get_index())

func _continue_game() -> void:
	if not MetaProgress.store.error.is_empty() or MetaProgress.active.is_empty():
		return
	if RunCheckpoint.valid(MetaProgress.active):
		MetaProgress.resume = true
		get_tree().change_scene_to_file(GAME)
	else:
		_confirm_abandon(true)

func _new_game() -> void:
	if not MetaProgress.recover():
		currency_label.text = "미정산 결과 복구 실패"
		return
	if MetaProgress.active.is_empty():
		get_tree().change_scene_to_file(CHARACTER_SELECT)
		return
	_confirm_abandon(false)

func _confirm_abandon(incompatible: bool) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text = "기존 게임을 포기하고 마지막 체크포인트 기준으로 정산합니다."
	var data: Dictionary = MetaProgress.active.duplicate(true)
	if incompatible:
		dialog.title = "이어하기 불가"
		dialog.dialog_text = "이 저장본의 콘텐츠를 현재 버전에서 불러올 수 없습니다. 마지막 체크포인트를 포기로 정산할까요?"
	if not RunCheckpoint.can_abandon(data):
		dialog.dialog_text = "정산에 필요한 기록을 읽을 수 없습니다. 저장본을 보존합니다."
		dialog.get_ok_button().disabled = true
	add_child(dialog)
	dialog.canceled.connect(dialog.queue_free)
	dialog.confirmed.connect(func():
		dialog.queue_free()
		if MetaProgress.active != data or not MetaProgress.store.error.is_empty():
			return
		if not RunCheckpoint.can_abandon(data):
			currency_label.text = "유효한 정산 기록을 확인할 수 없어 저장본을 보존합니다."
			return
		if MetaProgress.settle(RunCheckpoint.record(data.id, data.run, "abandon").merged({"holdings_history": data.get("holdings_history", [])})):
			get_tree().change_scene_to_file(CHARACTER_SELECT)
		else:
			currency_label.text = "기존 게임 정산 실패")
	dialog.popup_centered()

func _update_currency(amount: int) -> void:
	currency_label.text = "영구 재화: %d" % amount
