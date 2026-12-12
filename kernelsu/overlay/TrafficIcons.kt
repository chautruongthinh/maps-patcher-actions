package local.maps.traffic

import app.morphe.patcher.patch.rawResourcePatch

private object OverlayAssets

internal val trafficIcons = rawResourcePatch {
    execute {
        val loader = OverlayAssets::class.java
        val index = requireNotNull(loader.getResourceAsStream("/maps/waze/index.txt"))
        for (name in index.bufferedReader().use { it.readLines() }.filter { it.isNotBlank() }) {
            val file = get("assets/ungoogled/waze/$name")
            file.parentFile.mkdirs()
            requireNotNull(loader.getResourceAsStream("/maps/waze/$name")).use { input ->
                file.outputStream().use { output -> input.copyTo(output) }
            }
        }
    }
}
