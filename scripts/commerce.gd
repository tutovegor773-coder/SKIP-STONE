## Provider contract. The offline build installs no SDK or product identifiers.
extends Node

signal rewarded(amount: int)
signal cosmetic_granted(id: String)
var ads_disabled := false
var in_throw := false
var _provider: Object

func install(provider: Object) -> void:
	_provider = provider
	_provider.reward_verified.connect(func(amount: int):
		if amount > 0: rewarded.emit(amount))
	_provider.purchase_verified.connect(func(id: String): cosmetic_granted.emit(id))

func can_reward() -> bool:
	return is_instance_valid(_provider) and not in_throw and not ads_disabled and _provider.has_reward()

func request_reward() -> void:
	if can_reward():
		_provider.show_rewarded()

func purchase(id: String) -> void:
	if is_instance_valid(_provider) and not in_throw:
		_provider.purchase(id)