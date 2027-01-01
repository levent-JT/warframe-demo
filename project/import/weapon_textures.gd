@tool
extends EditorScenePostImport

# Keep imported GLBs self-contained. Shared ORM maps must stay shared.
func _post_import(scene: Node) -> Object:
	var converted := {}
	var materials := {}
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		if not instance.mesh:
			continue
		for i in instance.mesh.get_surface_count():
			var material := instance.get_active_material(i) as BaseMaterial3D
			if not material or materials.has(material):
				continue
			materials[material] = true
			for slot in [&"albedo_texture", &"metallic_texture", &"roughness_texture", &"ao_texture", &"normal_texture"]:
				var source := material.get(slot) as ImageTexture
				if not source:
					continue
				if not converted.has(source):
					converted[source] = _lossless(source)
				material.set(slot, converted[source])
	return scene


func _lossless(source: ImageTexture) -> Texture2D:
	var image := source.get_image()
	if not image or image.is_compressed():
		return source
	var texture := PortableCompressedTexture2D.new()
	texture.keep_compressed_buffer = true
	texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	# Lossless codecs may omit alpha or RGB beneath fully transparent texels.
	# Keep the original in those cases, including any differences in mip levels.
	var check := texture.get_image()
	if not check or check.get_format() != image.get_format() or check.get_size() != image.get_size() \
			or check.get_mipmap_count() != image.get_mipmap_count() or check.get_data() != image.get_data():
		return source
	texture.resource_name = source.resource_name
	return texture
