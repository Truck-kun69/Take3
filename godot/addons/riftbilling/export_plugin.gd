@tool
extends EditorPlugin
## RiftBilling: hands the Android plugin (android/riftbilling, built by tools/build_billing_plugin.sh into bin/)
## and Play Billing Library to a Gradle export, so only the Play bundle (tools/build_android.sh aab) carries the
## "RiftBilling" singleton and the BILLING permission. The plain APK export (no Gradle) gets nothing, and nothing
## here touches the AAR until a Gradle export asks for it: a fresh checkout without bin/ loads cleanly.

var _export: EditorExportPlugin

func _enter_tree() -> void:
	_export = RiftBillingExport.new()
	add_export_plugin(_export)

func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null


class RiftBillingExport extends EditorExportPlugin:
	const AAR := "res://addons/riftbilling/bin/RiftBilling.aar"
	const DEPENDENCIES := ["com.android.billingclient:billing:9.2.1"]

	func _get_name() -> String:
		return "RiftBilling"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		if not _gradle(): return PackedStringArray()
		if not FileAccess.file_exists(AAR):
			push_error("RiftBilling: %s is missing; run tools/build_billing_plugin.sh (tools/build_android.sh aab does)" % AAR)
		return PackedStringArray([AAR])

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		if not _gradle(): return PackedStringArray()
		return PackedStringArray(DEPENDENCIES)

	## Only a Gradle build can take an AAR and Maven dependencies; the prebuilt-APK export is left as it is.
	func _gradle() -> bool:
		var preset := get_export_preset()
		return preset != null and bool(preset.get_or_env("gradle_build/use_gradle_build", ""))
