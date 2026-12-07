@tool
class_name SignalCode
## The connection codes players swap to go online (NetSession): an offer or
## an answer (session description + ICE candidates) as gzipped JSON in
## base64, behind a short prefix so a wrong paste is easy to spot.

const PREFIX := "SCRAP1:"
## Largest unpacked code accepted (bytes).
const MAX_SIZE := 65536


static func encode(data: Dictionary) -> String:
	var bytes := JSON.stringify(data).to_utf8_buffer()
	var packed := bytes.compress(FileAccess.COMPRESSION_GZIP)
	return PREFIX + str(bytes.size()) + ":" + Marshalls.raw_to_base64(packed)


## The data in `code`, or {} if it isn't a valid code (spaces and line breaks are ignored).
static func decode(code: String) -> Dictionary:
	code = code.strip_edges().replace("\n", "").replace("\r", "").replace(" ", "")
	if not code.begins_with(PREFIX):
		return {}
	var parts := code.substr(PREFIX.length()).split(":", true, 1)
	if parts.size() != 2 or not parts[0].is_valid_int():
		return {}
	var size := parts[0].to_int()
	if size <= 0 or size > MAX_SIZE:
		return {}
	var packed := Marshalls.base64_to_raw(parts[1])
	if packed.is_empty():
		return {}
	var bytes := packed.decompress(size, FileAccess.COMPRESSION_GZIP)
	if bytes.is_empty():
		return {}
	var data = JSON.parse_string(bytes.get_string_from_utf8())
	return data if data is Dictionary else {}
