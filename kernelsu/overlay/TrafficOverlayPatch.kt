package local.maps.traffic

import app.morphe.patcher.extensions.InstructionExtensions.addInstruction
import app.morphe.patcher.patch.BytecodePatchContext
import org.ungoogled.patches.shared.Constants.COMPATIBILITY_MAPS
import org.ungoogled.patches.maps.ui.sharedExtensionPatch
import app.morphe.patcher.patch.PatchException
import app.morphe.patcher.patch.bytecodePatch

@Suppress("unused")
val trafficOverlay = bytecodePatch(
    name = "Phone speed overlay",
    description = "Display speed data shared by the VIETMAP LIVE widget or Waze Mod.",
) {
    compatibleWith(COMPATIBILITY_MAPS)
    dependsOn(trafficIcons, sharedExtensionPatch)
    execute {
        classDefBy("Lcom/google/android/maps/MapsActivity;")
        installOnCreate("Lorg/ungoogled/car/PhoneSpeedLimit;")
    }
}

internal fun BytecodePatchContext.installOnCreate(extension: String) {
    val application = classDefBy("Lcom/google/android/apps/gmm/base/app/GoogleMapsApplication;")
    val owner = when (packageMetadata.versionCode) {
        "1068916962" -> application.superclass ?: throw PatchException("Missing Maps application superclass")
        "1068929003" -> application.type
        else -> throw PatchException("Unsupported Maps versionCode")
    }
    val app = mutableClassDefBy(owner)
    val onCreate = app.methods.single { it.name == "onCreate" && it.parameterTypes.isEmpty() && it.returnType == "V" }
    onCreate.addInstruction(0, "invoke-static/range {p0 .. p0}, $extension->install(Landroid/content/Context;)V")
}
