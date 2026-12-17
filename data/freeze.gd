extends RefCounted
## Built tables must behave like `const` ones: writing to a row fails loudly instead of corrupting the table.

static func deep(v: Variant) -> Variant:
	if v is Dictionary:
		for k: Variant in v:
			deep(v[k])
		v.make_read_only()
	elif v is Array:
		for x: Variant in v:
			deep(x)
		v.make_read_only()
	return v
