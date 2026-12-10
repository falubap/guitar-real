class_name ChartFormat
extends RefCounted
## Constants for the .grchart format. Authoritative spec: docs/chart-format.md (Phase 3).

const FORMAT_ID: String = "grchart"
const VERSION: int = 1


## True when a chart declaring [param major_version] can be loaded by this build.
static func is_supported_version(major_version: int) -> bool:
	return major_version == VERSION
