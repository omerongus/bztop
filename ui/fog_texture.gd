class_name FogTexture
extends RefCounted
## Turns a FogGrid into a texture (one pixel per cell, black with alpha by
## state) for anything that draws the fog on a plane: the top-down FogVisual
## and the minimap. Draw it stretched over the grid's area with linear
## filtering for soft edges.

## Darkness of ground never seen / seen before but not now.
const UNSEEN_ALPHA := 0.88
const EXPLORED_ALPHA := 0.5

var texture: ImageTexture
var _image: Image


## Refreshes the texture from `grid`.
func update(grid: FogGrid) -> void:
	if _image == null or _image.get_width() != grid.width or _image.get_height() != grid.height:
		_image = Image.create(grid.width, grid.height, false, Image.FORMAT_LA8)
	var data := PackedByteArray()
	data.resize(grid.width * grid.height * 2)
	var alpha := PackedByteArray([int(UNSEEN_ALPHA * 255), int(EXPLORED_ALPHA * 255), 0])  # by State
	var cells := grid.cells
	for i in cells.size():
		data[i * 2 + 1] = alpha[cells[i]]
	_image.set_data(grid.width, grid.height, false, Image.FORMAT_LA8, data)
	if texture == null or texture.get_size() != Vector2(grid.width, grid.height):
		texture = ImageTexture.create_from_image(_image)
	else:
		texture.update(_image)


## Ground rectangle covered by the texture.
static func area_of(grid: FogGrid) -> Rect2:
	return Rect2(grid.origin, Vector2(grid.width, grid.height) * grid.cell_size)
