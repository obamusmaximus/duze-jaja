class_name TuningEntry
extends FoldableContainer
## Debug: one tuning resource in the panel, folded at first. Its rows are built the first time it opens, so the panel
## opens at once however many resources there are.

var resource: Resource
var _favourites: TuningFavourites
var _on_hover: Callable


func setup(target: Resource, entry_title: String, favourites: TuningFavourites, on_hover: Callable) -> void:
	resource = target
	_favourites = favourites
	_on_hover = on_hover
	title = entry_title
	tooltip_text = resource.resource_path.get_file()
	theme_type_variation = &"TuningEntry"
	folded = true
	folding_changed.connect(func(is_folded: bool) -> void:
		if not is_folded:
			fill())


## Builds the rows if they aren't yet.
func fill() -> void:
	if get_child_count() == 0:
		var margin := MarginContainer.new()
		margin.theme_type_variation = &"TuningEntryMargin"
		margin.add_child(TuningFields.build(resource, _favourites, _on_hover))
		add_child(margin)
