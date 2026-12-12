@tool
extends VBoxContainer
@onready var apply_changes_button: Button = $Apply/ApplyChangesButton
@onready var element_selection: OptionButton = $Element/ElementSelection
@onready var name_field: LineEdit = $Name/NameField
@onready var type_selection: OptionButton = $Type/TypeSelection
@onready var move_type_selection: OptionButton = $MoveType/MoveTypeSelection
@onready var behavior_picker: EditorResourcePicker = $HBoxContainer/BehaviorPicker
@onready var collision_selection: CheckBox = $GeneratesCollisions/CenterContainer/CollisionSelection


# ----------------------------------------------------------- Visuals
@onready var color_selection: ColorPickerButton = $VisualSection/VBoxContainer/Color/ColorSelection
@onready var noise_strength_field: SpinBox = $VisualSection/VBoxContainer/NoiseStrength/NoiseStrengthField

# ----------------------------------------------------------- Flags
@onready var flags_parent: VBoxContainer = $FlagSection/FlagsParent
@onready var add_flag_button: Button = $FlagSection/FlagsParent/AddFlagButton

@onready var flammable_options: FoldableContainer = $FlagSection/FlagsParent/FlammableOptions
@onready var flame_options_parent: VBoxContainer = $FlagSection/FlagsParent/FlammableOptions/flameOptionsParent

# ----------------------------------------------------------- Danger Zone
@onready var delete_element_button: Button = $DangerSection/VBoxContainer/DeleteElement/DeleteElementButton
@onready var reset_defaults_button: Button = $DangerSection/VBoxContainer/ResetDefaults/ResetDefaultsButton

# ----------------------------------------------------------- Reactions
@onready var reactions_parent: VBoxContainer = $ReactionSection/VboxCont/ReactionsParent/VBoxContainer
@onready var add_reaction_button: Button = $ReactionSection/VboxCont/AddReactionButton

static var req_type_movement: Dictionary[StringName, StringName] = {
	&"STATIC": &"NONE",
}

const add_icon := preload("uid://0wfxwmclxoui")

const reaction_editor_path: String = "uid://bufawshn4aprg"

var temp_element_names: Array[StringName]

var E_storage_ref: ElementStorage

var temp_attributes: Dictionary[StringName, ElementAttributes]

var selected_element: StringName = &"AIR"

signal changes_applied

func _ready() -> void:
	E_storage_ref = SandInfo.GetElementResource()
	
	fill_movetype_button()
	
	#fill element type selector
	type_selection.clear()
	for type in SandInfo.GetElementTypes():
		type_selection.add_item(type)
	
	setup_flag_options_sections()
	
	set_temp_to_actual()
	update_element_selector()
	update_button_states()
	update_flag_list()
	update_reaction_section()
	
	decide_behavior_visibility()
	decide_flammable_visibility()
	
	# ------------- Connections -------------- #
	apply_changes_button.pressed.connect(apply_changes)
	element_selection.item_selected.connect(_new_selected_element)
	name_field.text_submitted.connect(_new_element_name)
	type_selection.item_selected.connect(_type_changed)
	move_type_selection.item_selected.connect(_move_type_changed)
	behavior_picker.resource_changed.connect(_custom_behavior_changed)
	collision_selection.toggled.connect(collision_mode_changed)
	
	color_selection.popup_closed.connect(_color_changed)
	noise_strength_field.value_changed.connect(_noise_strength_changed)
	
	add_flag_button.pressed.connect(add_flag)
	
	reset_defaults_button.pressed.connect(_reset_defaults)
	delete_element_button.pressed.connect(_delete_selected_element)
	
	add_reaction_button.pressed.connect(_add_reaction)
	

func fill_movetype_button():
	move_type_selection.clear()
	
	var move_types: Array[StringName] = ElementAttributes.GetMoveTypes()
	
	for type: StringName in move_types:
		move_type_selection.add_item(type, -1)

func update_element_selector(keep_idx: bool = false):
	# --------- Element Selection ------------- #
	var idx: int = element_selection.selected
	
	element_selection.clear()
	var i: int = 0
	for name in temp_element_names:
		element_selection.add_item(name)
		var new_icon: Image = Image.create_empty(15, 15, false, Image.Format.FORMAT_RGBA8)
		new_icon.fill(temp_attributes[name].BaseColor)
		element_selection.set_item_icon(i, ImageTexture.create_from_image(new_icon))
		
		i += 1
	element_selection.add_item("Add Element")
	element_selection.set_item_icon(-1, add_icon)
	
	if keep_idx:
		element_selection.select(idx)
	else:
		element_selection.select(0)
	# ---------------------------------------- #

func fill_optionbutton_with_elements(op_but: OptionButton, option_for_any: bool, keep_idx: bool = false):
	# --------- Element Selection ------------- #
	var idx: int = op_but.selected
	
	op_but.clear()
	var i: int = 0
	for name in temp_element_names:
		op_but.add_item(name)
		var new_icon: Image = Image.create_empty(15, 15, false, Image.Format.FORMAT_RGBA8)
		new_icon.fill(temp_attributes[name].BaseColor)
		op_but.set_item_icon(i, ImageTexture.create_from_image(new_icon))
		
		i += 1
	if(option_for_any):
		op_but.add_item("Any")
	
	if keep_idx:
		op_but.select(idx)
	else:
		op_but.select(0)
	# ---------------------------------------- #

func update_flag_list():
	# Delete existing selectors
	for selector in flags_parent.get_children():
		if selector is AttributeSelector:
			selector.queue_free()
	
	# Create new selectors
	var selected_element: StringName = get_selected_element()
	
	var idx: int = 0
	for flag_idx in temp_attributes[selected_element].Flags:
		create_flag_selector(idx, flag_idx)
		idx += 1
	
	decide_flammable_visibility()

func update_button_states():
	var selected_element: StringName = get_selected_element()
	
	behavior_picker.edited_resource = temp_attributes[selected_element].CustomBehavior
	# ------------- Element Name -------------- #
	name_field.text = selected_element
	# ------------- Element Selector -------------- #
	if element_selection.item_count > temp_element_names.size() + 1:
		element_selection.remove_item(element_selection.item_count)
	
	type_selection.select(int(temp_attributes[selected_element].Type))
	
	move_type_selection.select(int(temp_attributes[selected_element].MovementType))
	
	if temp_attributes[selected_element].GetTypeStrN() in req_type_movement.keys():
		move_type_selection.get_parent().hide()
	else:
		move_type_selection.get_parent().show()
	
	collision_selection.button_pressed = temp_attributes[selected_element].GeneratesCollisions
	
	# ------------- Visuals --------------------- #
	color_selection.color = temp_attributes[selected_element].BaseColor
	noise_strength_field.value = temp_attributes[selected_element].NoiseStrength
	
	# --------------- Fields
	# ------ FLAMMABLE
	var idx: int = 0
	for child: HBoxContainer in flame_options_parent.get_children():
		var picker: SpinBox = child.get_child(-1)
		match idx:
			0: # BurnSpeed
				picker.set_value_no_signal(temp_attributes[selected_element].BurnSpeed)
			1: # SpreadResistance
				picker.set_value_no_signal(temp_attributes[selected_element].SpreadResistance)
		idx += 1


func set_temp_to_actual():
	if E_storage_ref.AllElementAttributes.size() > 0:
		temp_element_names = E_storage_ref.ElementOrder
		
		temp_attributes = E_storage_ref.AllElementAttributes.duplicate(true)
	
	set_temp_attribute_names()

func set_actual_to_temp():
	E_storage_ref.AllElementAttributes = temp_attributes.duplicate_deep()
	
	E_storage_ref.ElementOrder = temp_element_names

func _reset_defaults():
	
	E_storage_ref.ResetDefaults()
	set_temp_attribute_names()
	
	await set_temp_to_actual()
	update_element_selector()
	update_button_states()
	update_flag_list()
	update_reaction_section()

func apply_changes():
	set_actual_to_temp()
	E_storage_ref.UpdateIds()
	E_storage_ref.ConnectSavedSignals()
	SandInfo.SaveElementStorage()
	ElementEnumGenerator.GenerateElementAttributes()
	changes_applied.emit()

func get_selected_element() -> StringName:
	if temp_element_names.size() > 0:
		return temp_element_names[element_selection.selected]
	else:
		return &"None"

func set_temp_attribute_names():
	for ename in temp_element_names:
		temp_attributes[ename].StringName = ename;

func add_placeholder_element():
	var count: int = 0
	for name in temp_element_names:
		if name.contains("ELEMENT"):
			count += 1
	
	temp_element_names.append("ELEMENT" + str(count))
	temp_attributes.get_or_add(StringName("ELEMENT" + str(count)), ElementStorage.GetDefaultElement())

func create_flag_selector(edit_idx: int, selection: int = 0):
	var new_attributes: AttributeSelector = AttributeSelector.new()
	new_attributes.this_index = edit_idx
	new_attributes.selected_index = selection
	new_attributes.options = SandInfo.GetElementFlagsAsString()
	flags_parent.add_child(new_attributes)
	
	new_attributes.attribute_deleted.connect(_flag_removed)
	new_attributes.attribute_updated.connect(_flag_changed)
	
	new_attributes.create_children()
	flags_parent.move_child(add_flag_button, -1)

func add_flag():
	var selected_element: StringName = get_selected_element()
	
	temp_attributes[selected_element].Flags.append(0)
	
	create_flag_selector(temp_attributes[selected_element].GetFlagsCount() - 1)
	
	decide_flammable_visibility()

func update_reaction_section():
	selected_element = get_selected_element()
	
	# delete existing reaction sections
	for child: Control in reactions_parent.get_children():
		if(child is HBoxContainer):
			child.queue_free()
	
	# create a new editor for each existing reaction
	for reaction_num: int in temp_attributes[selected_element].Reactions.size():
		add_reaction_editor(reaction_num)

func add_reaction_editor(reaction_num: int):
	selected_element = get_selected_element()
	
	var current_element: ElementAttributes = temp_attributes[selected_element]
	if(reaction_num >= current_element.Reactions.size()):
		create_new_reaction()
	
	var new_editor: Control = load(reaction_editor_path).instantiate()
	
	reactions_parent.add_child(new_editor)
	
	new_editor.removed.connect(_on_reaction_removed)
	
	new_editor.setup(reaction_num, self)

##returns the reaction index of the newly created reaction.
func create_new_reaction() -> int:
	selected_element = get_selected_element()

	var current_element: ElementAttributes = temp_attributes[selected_element]
	
	current_element.AddReaction(ElementAttributes.GetDefaultReaction())
	
	return current_element.Reactions.size() - 1

## spawns AttributeSelectors that correspond with the flag options; should be called in _ready()
func setup_flag_options_sections():
	# add things for FLAMMABLE -----------------------
	
	var burnspeed_tooltip: String = "How long, in seconds, it takes for the element to burn completely."
	var spreadresistance_tooltip: String = "The percent chance, from 0-1, for the element to resist being caught on fire every tick."
	
	add_flag_options_selector(flame_options_parent, "Burn Speed ", AttributeSelector.Types.NUMBER, _on_burnspeed_changed, 255, false, burnspeed_tooltip)
	add_flag_options_selector(flame_options_parent, "Spread Resistance ", AttributeSelector.Types.NUMBER, _on_spreadresistance_changed, 1.0, false, spreadresistance_tooltip)
	
	# ------------------------------------------------
	

func add_flag_options_selector(parent: VBoxContainer, title: String, type: AttributeSelector.Types, value_changed_func_connection: Callable, max_val: float = 255, rounded: bool = true, tooltip: String = ""):
	
	var new_selector: AttributeSelector = AttributeSelector.new()
	new_selector.type = type
	new_selector.tooltip = tooltip
	
	parent.add_child(new_selector)
	
	new_selector.create_children(value_changed_func_connection, title, max_val, rounded, false)
	

func decide_behavior_visibility():
	# show/hide custombehavior based on what was selected
	if(temp_attributes[get_selected_element()].GetMoveTypeStrN() == &"CUSTOM"):
		$HBoxContainer.show()
	else:
		$HBoxContainer.hide()

func decide_flammable_visibility():
	if(temp_attributes[get_selected_element()].ContainsFlag(0)):
		flammable_options.show()
	else:
		flammable_options.hide()

# -------------------- Signals ------------------- #
func _new_selected_element(index: int):
	if index == temp_element_names.size():
		add_placeholder_element()
		
		update_element_selector()
		
		element_selection.selected = index
	
	update_flag_list()
	
	update_reaction_section()
	
	update_button_states()
	
	decide_behavior_visibility()
	decide_flammable_visibility()

func _custom_behavior_changed(new_behavior: ElementBehavior):
	temp_attributes[get_selected_element()].CustomBehavior = new_behavior

func _flag_removed(index: int):
	temp_attributes[get_selected_element()].Flags.remove_at(index)
	update_flag_list()

func _flag_changed(attribute_idx: int, flag_selection_idx: int):
	temp_attributes[get_selected_element()].Flags[attribute_idx] = flag_selection_idx
	
	decide_flammable_visibility()

func _new_element_name(new_text: String):
	var old_name: StringName = get_selected_element()
	
	if ElementStorage.GetDefaultElementDict().has(old_name):
		name_field.text = old_name
		return
	
	var attributes: ElementAttributes = temp_attributes[old_name]
	attributes.StringName = new_text
	
	temp_element_names[element_selection.selected] = new_text
	temp_attributes.erase(old_name)
	temp_attributes.get_or_add(new_text, attributes)
	
	update_element_selector(true)

func _color_changed():
	
	temp_attributes[get_selected_element()].BaseColor = color_selection.color
	
	update_button_states()
	update_element_selector(true)

func _noise_strength_changed(new_val: float):
	
	temp_attributes[get_selected_element()].NoiseStrength = new_val
	
	

func _delete_selected_element():
	var selected_element_name: StringName = get_selected_element()
	if ElementStorage.GetDefaultElementDict().has(selected_element_name):
		printerr("Cannot delete a default element.")
		return
	
	temp_attributes.erase(selected_element_name)
	temp_element_names.erase(selected_element_name)
	
	update_element_selector()
	update_button_states()
	update_flag_list()

func _type_changed(index: int):
	var selected_element: StringName = get_selected_element()
	
	temp_attributes[selected_element].Type = index
	
	var type_strn: StringName = temp_attributes[selected_element].GetTypeStrN()
	
	if type_strn in req_type_movement.keys():
		temp_attributes[selected_element].MovementType = ElementAttributes.GetMoveTypes().find(req_type_movement[type_strn])
	
	update_button_states()

func _move_type_changed(index: int):
	var selected_element: StringName = get_selected_element()
	
	temp_attributes[selected_element].MovementType = index
	
	var movetype_strn: StringName = temp_attributes[selected_element].GetMoveTypeStrN()
	var type_strn: StringName = temp_attributes[selected_element].GetTypeStrN()
	
	if type_strn in req_type_movement.keys() and req_type_movement[type_strn] != movetype_strn:
		printerr("Cannot change the movement preset if the element type is one of the following: " + str(req_type_movement.keys()))
		
		temp_attributes[selected_element].MovementType = ElementAttributes.GetMoveTypes().find(req_type_movement[type_strn])
		update_button_states()
	
	# show/hide custombehavior based on what was selected
	if(movetype_strn == &"CUSTOM"):
		$HBoxContainer.show()
	else:
		$HBoxContainer.hide()
	
	decide_behavior_visibility()

func _add_reaction():
	selected_element = get_selected_element()
	add_reaction_editor(temp_attributes[selected_element].Reactions.size())

func _on_reaction_removed(reaction_num: int):
	selected_element = get_selected_element()
	#remove reaction from list
	temp_attributes[selected_element].RemoveReaction(reaction_num)
	# shift all editors indexes since the old one was removed
	update_reaction_section()

func collision_mode_changed(on: bool):
	
	temp_attributes[get_selected_element()].GeneratesCollisions = on

# ------ flammable
func _on_burnspeed_changed(new_value: int):
	temp_attributes[get_selected_element()].BurnSpeed = new_value

func _on_spreadresistance_changed(new_value: float):
	temp_attributes[get_selected_element()].SpreadResistance = new_value
