package local.maps.traffic

import app.morphe.patcher.patch.PatchException
import app.morphe.patcher.patch.bytecodePatch
import app.morphe.patcher.patch.rawResourcePatch
import org.ungoogled.patches.shared.Constants.COMPATIBILITY_MAPS
import org.ungoogled.patches.maps.ui.inputResource
import org.ungoogled.patches.maps.ui.refreshrate.frameRateHookPatch

val highRefresh = bytecodePatch(name = "120 refresh rate") {
    compatibleWith(COMPATIBILITY_MAPS)
    dependsOn(frameRateHookPatch)
    execute { installOnCreate("Lorg/ungoogled/ui/RefreshRate;") }
}

// SVG portion of ShindouAris BluePinPatch. Density split launcher PNGs are separate APKs.
val bluePin = rawResourcePatch(name = "Blue pin (map icons)") {
    compatibleWith(COMPATIBILITY_MAPS)
    execute {
        val colors = mapOf("#EA4335" to "#1967D2", "#FBBC04" to "#669DF6",
            "#FBBC05" to "#669DF6", "#34A853" to "#AECBFA")
        for (name in listOf("ic_maps_pin_icon_2020", "car_ic_logo_pin")) {
            val svg = get("", false).resolve(inputResource("raw/$name"))
            val original = requireNotNull(PinAssets::class.java.getResourceAsStream("/pins/$name.svg"))
                .bufferedReader().use { it.readText() }
            val blue = colors.entries.fold(original) { text, (from, to) -> text.replace(from, to, ignoreCase = true) }
            if (blue == original) throw PatchException("No expected Maps pin colors in $name")
            svg.parentFile.mkdirs()
            svg.writeText(blue)
        }
    }
}

private object PinAssets
