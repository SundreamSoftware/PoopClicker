class_name Big
extends RefCounted
## PP use the legacy decimal significand and exponent. Operations always return a
## value without modifying either operand. Compare values here, not via num().

const MAX_EXPONENT := 1_000_000_000
const MAX_FLOAT := 1.7976931348623157e308
const SUFFIXES := [
	"", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc",
	"UDc", "DDc", "TDc", "QaDc", "QiDc", "SxDc", "SpDc", "OcDc", "NoDc", "Vg"
]

var m := 0.0
var e := 0
# A display preference for the current player. Arithmetic and persistence
# always use the same mantissa/exponent pair regardless of notation.
static var scientific := false


func _init(mantissa: float = 0.0, exponent: int = 0) -> void:
	if not is_finite(mantissa) or mantissa == 0.0:
		return
	var magnitude := absf(mantissa)
	var shift := 0
	if magnitude >= 10.0 or magnitude < 1.0:
		# pow(10,-324) underflows, so rescale subnormals first.
		if magnitude < 1e-300:
			magnitude *= 1e300
			shift -= 300
		var order := roundi(log(magnitude) / log(10.0))
		magnitude /= _scale(order)
		shift += order
		# Avoid log rounding moving powers of ten across a display boundary.
		if magnitude >= 10.0:
			magnitude /= 10.0
			shift += 1
		elif magnitude < 1.0:
			magnitude *= 10.0
			shift -= 1
	exponent = clampi(exponent, -2 * MAX_EXPONENT, 2 * MAX_EXPONENT) + shift
	if exponent < -MAX_EXPONENT:
		return
	if exponent > MAX_EXPONENT:
		exponent = MAX_EXPONENT
		magnitude = 9.999999999999998
	m = signf(mantissa) * magnitude
	e = exponent


# Match decimal literals even when libm rounds 10^23 up by one ULP.
static func _scale(order: int) -> float:
	return 1.0e23 if order == 23 else pow(10.0, order)


static func of(value: Variant) -> Big:
	if value is Big:
		return value
	if value is Dictionary:
		var mantissa: Variant = value.get("m", 0)
		var exponent: Variant = value.get("e", 0)
		if (mantissa is float or mantissa is int) and (exponent is int or exponent is float):
			if is_finite(exponent):
				return Big.new(mantissa, floori(clampf(exponent, -2e9, 2e9)))
	elif value is int or value is float:
		return Big.new(value)
	elif value is String:
		var fields := String(value).strip_edges().to_lower().split("e")
		if fields.size() == 1 and fields[0].is_valid_float():
			return Big.new(fields[0].to_float())
		if fields.size() == 2 and fields[0].is_valid_float() and fields[1].is_valid_int():
			return Big.new(fields[0].to_float(), fields[1].to_int())
	return Big.new()


func data() -> Dictionary:
	return {"m": m, "e": e}


## Only for finite, bounded metrics and display. PP arithmetic retains e.
func num() -> float:
	if e < -308:
		return 0.0
	if e > 308 or (e == 308 and absf(m) > MAX_FLOAT / 1e308):
		return signf(m) * MAX_FLOAT
	return m * _scale(e)


func add(other: Variant) -> Big:
	var b := of(other)
	if b.m == 0.0:
		return self
	if m == 0.0:
		return b
	var diff := e - b.e
	if diff >= 15:
		return self
	if diff <= -15:
		return b
	if diff >= 0:
		return Big.new(m + b.m / pow(10.0, diff), e)
	return Big.new(b.m + m / pow(10.0, -diff), b.e)


func sub(other: Variant) -> Big:
	var b := of(other)
	return add(Big.new(-b.m, b.e))


func mul(other: Variant) -> Big:
	var b := of(other)
	return Big.new(m * b.m, e + b.e)


func div(other: Variant) -> Big:
	var b := of(other)
	return Big.new() if b.m == 0.0 else Big.new(m / b.m, e - b.e)


func power(exponent: float) -> Big:
	if not is_finite(exponent):
		return Big.new()
	if exponent == 0.0 or m == 0.0:
		return Big.new(1.0 if exponent <= 0.0 else 0.0)
	var total := clampf((log(absf(m)) / log(10.0) + e) * exponent, -2e9, 2e9)
	var order := floori(total)
	var polarity := -1.0 if m < 0 and absf(fmod(exponent, 2)) == 1 else 1.0
	return Big.new(polarity * pow(10.0, total - order), order)


func cmp(other: Variant) -> int:
	var b := of(other)
	if signf(m) != signf(b.m) or e == b.e:
		return int(signf(m - b.m))
	return signi(e - b.e) * int(signf(m))


func gt(other: Variant) -> bool:
	return cmp(other) > 0


func gte(other: Variant) -> bool:
	return cmp(other) >= 0


func lt(other: Variant) -> bool:
	return cmp(other) < 0


func lte(other: Variant) -> bool:
	return cmp(other) <= 0


# String.format rounds exact ties to even. JS toFixed rounds a positive
# tie upward. A scaled tie is exact only when the original binary number
# has no fractional bits left after multiplication by 2^(digits+1).
static func _fixed(value: float, digits: int) -> String:
	var scale := pow(10.0, digits)
	var scaled := value * scale
	if scaled - floorf(scaled) == 0.5:
		var binary := value * (1 << (digits + 1))
		if binary == floorf(binary):
			value = ceilf(scaled) / scale
	return "%.*f" % [digits, value]


func fmt(digits: int = 2) -> String:
	if m == 0.0:
		return "0"
	digits = clampi(digits, 0, 12)
	var prefix := "-" if m < 0 else ""
	var group := floori(e / 3.0)
	var displayed: String
	if group >= SUFFIXES.size() or (scientific and group >= 1):
		var mantissa := _fixed(absf(m), digits)
		# Normalise rounding at the boundary, e.g. 9.999e12 becomes 1.00e13.
		if mantissa.to_float() >= 10.0:
			displayed = _fixed(1.0, digits) + "e" + str(e + 1)
		else:
			displayed = mantissa + "e" + str(e)
	else:
		var value := absf(num()) if group <= 0 else absf(m) * pow(10.0, e % 3)
		if group <= 0 and value >= 100:
			# Decimal normalization of whole numbers can reconstruct one ULP
			# below the integer (688 -> 687.999...). Only undo it when the
			# rounded integer has exactly the same normalized significand.
			var whole := floori(value)
			if value > whole and absf(m) == Big.of(whole + 1).m:
				whole += 1
			displayed = str(whole)
		else:
			var decimals := mini(digits, 2) if group <= 0 else digits
			if value >= 10:
				decimals = 0 if value >= 100 else 1
			displayed = _fixed(value, decimals)
			if decimals > 0:
				displayed = displayed.rstrip("0").trim_suffix(".")
		if group > 0:
			displayed += SUFFIXES[group]
	if TranslationServer.get_locale().begins_with("pl"):
		displayed = displayed.replace(".", ",")
	return prefix + displayed
