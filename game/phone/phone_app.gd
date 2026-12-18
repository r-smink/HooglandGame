class_name PhoneApp
extends Control
## One app on the phone of the hero. A script in Phone.APPS that extends this class is created by the phone, gets
## setup() once and is shown inside the screen of the phone while it is open. The phone gives it the size of the
## screen (about 340 by 600 pixels, portrait) and takes care of the frame, the status bar and the back button.

var phone: Phone = null


## Called once, before the app enters the tree.
func setup(owner_phone: Phone) -> void:
	phone = owner_phone


## Short name without spaces, for example &"messages".
func get_id() -> StringName:
	return &""


## The name below the icon, already translated.
func get_title() -> String:
	return ""


## Color of the icon on the home screen.
func get_color() -> Color:
	return Color(0.3, 0.5, 0.8)


## One or two letters on the icon. No emoji: the font of the game does not have them.
func get_glyph() -> String:
	return get_title().left(1)


## False hides the app from the home screen, for example until somebody installs it.
func is_installed() -> bool:
	return true


## The number in the red dot on the icon, 0 for none.
func get_badge() -> int:
	return 0


## The app comes on screen.
func opened() -> void:
	pass


## The app leaves the screen, or the phone is put away.
func closed() -> void:
	pass


## The back button. Return true when the app used it itself, false to go to the home screen.
func go_back() -> bool:
	return false
