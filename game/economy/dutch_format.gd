class_name DutchFormat
extends RefCounted
## Numbers the Dutch way: a comma for decimals and dots between thousands.


static func number(value: float, decimals: int) -> String:
	var text := String.num(absf(value), decimals).pad_decimals(decimals)
	var parts := text.split(".")
	var whole := parts[0]
	var position := whole.length() - 3
	while position > 0:
		whole = whole.insert(position, ".")
		position -= 3
	var is_negative := value < 0.0 and text.to_float() > 0.0
	return ("-" if is_negative else "") + whole + ("," + parts[1] if decimals > 0 else "")


static func euros(value: float) -> String:
	return ("- € " if roundi(value * 100.0) < 0 else "€ ") + number(absf(value), 2)


## With a plus or minus sign in front.
static func change(value: float) -> String:
	return ("- € " if value < 0.0 else "+ € ") + number(absf(value), 2)


static func liters(value: float) -> String:
	return number(value, 1) + " l"
