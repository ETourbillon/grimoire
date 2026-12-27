class_name TestSuite
extends RefCounted

var errors: PackedStringArray = []
var checks: int = 0


func check_eq(actual: Variant, expected: Variant, label: String = "") -> void:
	checks += 1
	if actual != expected:
		errors.append("%s attendu %s, obtenu %s" % [label, expected, actual])
