extends RefCounted
## One pass over the *bundled* DCSS 0.34.1 archive. No external ZIP input.
## See qa-ember-20261219/payload_check.py when replacing the engine data.
const PATH := "res://assets/dcss_dat.zip"
const SHA256 := "3cf715b02c12019db58bab27f09c9b1293146a19d8b53af7aba82064432f177e"
const COUNT := 1392
const BYTES := 12064238
const MARKER := ".ver_0341_haoke1"
const VERSION := "0.34.1-haoke1"
const BAD_SOURCE := "地牢数据不完整，请检查安装包。"
const WRITE_ERROR := "无法写入地牢数据，请检查剩余空间后重新启动。"


static func ready_at(base: String) -> bool:
	var marker := base.path_join(MARKER)
	return (FileAccess.file_exists(marker) and FileAccess.get_file_as_string(marker) == VERSION
		and FileAccess.file_exists(base.path_join("dat/clua/autofight.lua"))
		and FileAccess.file_exists(base.path_join("settings/safe_move_shift.txt")))


static func write_bytes(path: String, bytes: PackedByteArray) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	f.flush()
	var ok := f.get_error() == OK and f.get_length() == bytes.size()
	f.close()
	return ok


static func prepare(base: String, progress: Callable) -> String:
	if ready_at(base):
		return ""
	return install(FileAccess.get_file_as_bytes(PATH), base, progress)


static func install(blob: PackedByteArray, base: String, progress: Callable) -> String:
	# The exact package is checked before parsing offsets, filenames or sizes.
	# It only contains relative dat/ and settings/ entries. Never touch saves/.
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	if blob.is_empty() or digest.update(blob) != OK or digest.finish().hex_encode() != SHA256:
		return BAD_SOURCE
	var marker := base.path_join(MARKER)
	# A previous install might have lost a file even if the marker survived.
	if not write_bytes(marker, "pending".to_utf8_buffer()):
		return WRITE_ERROR
	var dirs := {}
	var offset := 0
	var unpacked := 0
	for entry in COUNT:
		if offset + 30 > blob.size() or blob.decode_u32(offset) != 0x04034b50:
			return BAD_SOURCE
		var packed := blob.decode_u32(offset + 18)
		var size := blob.decode_u32(offset + 22)
		var n := blob.decode_u16(offset + 26)
		var payload := offset + 30 + n + blob.decode_u16(offset + 28)
		var end := payload + packed
		if end + 8 > blob.size() or blob.decode_u16(offset + 6) != 0 or blob.decode_u16(offset + 8) != 8:
			return BAD_SOURCE
		var rel := blob.slice(offset + 30, offset + 30 + n).get_string_from_utf8()
		if not (rel.begins_with("dat/") or rel.begins_with("settings/")) or rel.simplify_path() != rel:
			return BAD_SOURCE
		# Both formats use DEFLATE. Give Godot a GZIP header and reuse the
		# entry's CRC32 and original length. No temp ZIP or per-file seek.
		var stream := blob.slice(payload - 10, end + 8)
		stream.encode_u32(0, 0x00088b1f)
		stream.encode_u32(4, 0)
		stream.encode_u16(8, 0xff00)
		stream.encode_u32(10 + packed, blob.decode_u32(offset + 14))
		stream.encode_u32(14 + packed, size)
		var contents := stream.decompress(size, FileAccess.COMPRESSION_GZIP)
		if contents.size() != size:
			return BAD_SOURCE
		var path := base.path_join(rel)
		var folder := path.get_base_dir()
		if not dirs.has(folder):
			if DirAccess.make_dir_recursive_absolute(folder) != OK:
				return WRITE_ERROR
			dirs[folder] = true
		if not write_bytes(path, contents):
			return WRITE_ERROR
		offset = end
		unpacked += size
		if (entry + 1) % 120 == 0 and progress.is_valid():
			progress.call(entry + 1, COUNT)
	if unpacked != BYTES or blob.decode_u32(offset) != 0x02014b50:
		return BAD_SOURCE
	if not write_bytes(marker, VERSION.to_utf8_buffer()):
		return WRITE_ERROR
	if progress.is_valid():
		progress.call(COUNT, COUNT)
	return ""
