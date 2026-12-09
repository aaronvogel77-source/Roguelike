class_name SafeArea
extends RefCounted
## The phone's safe area (notch / Dynamic Island) in viewport units.
## The web page covers the whole screen (viewport-fit=cover, owner 06.12.);
## backgrounds run to the edges, the controls stay inside the safe area.
## The page's head script keeps window.arcanaSafe = [left, top, right, bottom]
## in CSS pixels. "?safe=N" fakes N CSS pixels left and right (testing).


## The last insets measured (left, top, right, bottom): free-placed notes,
## guides and info windows keep clear of them (owner 09.12.: no text in the notch).
static var current: Array = [0.0, 0.0, 0.0, 0.0]


## The part of the screen clear of the notch, in viewport units.
static func rect(viewport: Viewport) -> Rect2:
	var view := viewport.get_visible_rect().size
	return Rect2(Vector2(current[0], current[1]), view - Vector2(current[0] + current[2], current[1] + current[3]))


## Insets as [left, top, right, bottom] in viewport units.
static func insets(viewport: Viewport) -> Array:
	if not OS.has_feature("web"):
		return [0.0, 0.0, 0.0, 0.0]
	var raw = JavaScriptBridge.eval("JSON.stringify(window.arcanaSafe || [0, 0, 0, 0])", true)
	var css = JSON.parse_string(str(raw))
	if not css is Array or css.size() < 4:
		css = [0, 0, 0, 0]
	var search := str(JavaScriptBridge.eval("window.location.search", true))
	var fake := RegEx.create_from_string("safe=(\\d+)").search(search)  # digits only: "safe=50&debug=1" is 50
	if fake != null:
		var amount := fake.get_string(1).to_int()
		css = [amount, 0, amount, 0]
	var css_width := float(JavaScriptBridge.eval("window.innerWidth", true))
	if css_width <= 0.0:
		return [0.0, 0.0, 0.0, 0.0]
	var factor := viewport.get_visible_rect().size.x / css_width
	return [float(css[0]) * factor, float(css[1]) * factor, float(css[2]) * factor, float(css[3]) * factor]


## Keeps a full-screen control inside the safe area (left and right; the top
## and bottom insets are 0 in landscape).
static func fit(control: Control) -> void:
	var apply := func() -> void:
		if not is_instance_valid(control) or control.get_viewport() == null:
			return
		var inset: Array = insets(control.get_viewport())
		current = inset
		control.offset_left = inset[0]
		control.offset_right = -float(inset[2])
	apply.call()
	control.get_viewport().size_changed.connect(apply)
