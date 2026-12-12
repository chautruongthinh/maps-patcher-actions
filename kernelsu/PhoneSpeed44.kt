package local.maps.traffic

import app.morphe.patcher.extensions.InstructionExtensions.addInstruction
import app.morphe.patcher.extensions.InstructionExtensions.addInstructions
import app.morphe.patcher.extensions.InstructionExtensions.replaceInstruction
import app.morphe.patcher.patch.PatchException
import app.morphe.patcher.patch.bytecodePatch
import com.android.tools.smali.dexlib2.iface.instruction.OneRegisterInstruction
import com.android.tools.smali.dexlib2.iface.instruction.ReferenceInstruction
import com.android.tools.smali.dexlib2.iface.reference.MethodReference
import com.android.tools.smali.dexlib2.iface.reference.StringReference
import org.ungoogled.patches.shared.Constants.COMPATIBILITY_MAPS

@Suppress("unused")
val phoneSpeed44 = bytecodePatch(name = "Phone speed overlay") {
    compatibleWith(COMPATIBILITY_MAPS)
    dependsOn(trafficIcons)
    extendWith("extensions/overlay.mpe")
    execute {
        var application = classDefBy("Lcom/google/android/apps/gmm/base/app/GoogleMapsApplication;")
        while (application.methods.none { it.name == "onCreate" && it.parameterTypes.isEmpty() }) {
            val parent = application.superclass ?: throw PatchException("Missing Maps application onCreate")
            if (parent.startsWith("Landroid/")) throw PatchException("Missing Maps application onCreate")
            application = classDefBy(parent)
        }
        val method = mutableClassDefBy(application.type).methods.single {
            it.name == "onCreate" && it.parameterTypes.isEmpty() && it.returnType == "V"
        }
        method.addInstruction(0, "invoke-static/range {p0 .. p0}, Llocal/maps/speed/car/PhoneSpeedLimit;->installWithCustomization(Landroid/content/Context;)V")
    }

    // The upstream bundle contributes this Activity during patch execution.
    finalize {
        val settings = mutableClassDefBy("Lorg/ungoogled/ui/CustomizationActivity;")
        val marker = mutableClassDefBy("Lorg/ungoogled/ui/Shapes;").methods.single { it.name == "phoneSpeedLimitPatched" && it.parameterTypes.isEmpty() }
        marker.replaceInstruction(0, "const/4 v0, 0x1")

        // The two speed overlays share preference keys. Use this module's style default in the UI too.
        val originalSpeed = mutableClassDefBy("Lorg/ungoogled/car/PhoneSpeedLimit;")
        val style = originalSpeed.methods.single { it.name == "style" && it.parameterTypes == listOf("Landroid/content/Context;") }
        style.addInstructions(0, """
            invoke-static/range {p0 .. p0}, Llocal/maps/speed/car/PhoneSpeedLimit;->style(Landroid/content/Context;)I
            move-result v0
            return v0
        """)

        // The upstream source page starts WazeModAccessActivity directly. That Activity is not
        // in the stock manifest on a root mount, so route the row through the local host dialog,
        // which also handles the VIETMAP widget binding flow.
        val alertPage = settings.methods.single { it.name == "buildAlertSourcePage" && it.parameterTypes == listOf("Landroid/widget/LinearLayout;") }
        val instructions = alertPage.implementation!!.instructions.toList()
        val manageLabel = instructions.withIndex().single { (_, instruction) ->
            (instruction as? ReferenceInstruction)?.reference.let { (it as? StringReference)?.string == "Manage alert access" }
        }.index
        val rowCall = instructions.withIndex().first { (index, instruction) ->
            index > manageLabel && (instruction as? ReferenceInstruction)?.reference.let { ref ->
                (ref as? MethodReference)?.name == "rowBase"
            }
        }.index
        val rowRegister = (instructions[rowCall + 1] as OneRegisterInstruction).registerA
        val listener = instructions.withIndex().first { (index, instruction) ->
            index > rowCall && (instruction as? ReferenceInstruction)?.reference.let { ref ->
                val method = ref as? MethodReference
                method?.definingClass == "Landroid/view/View;" && method.name == "setOnClickListener"
            }
        }.index
        alertPage.addInstruction(listener + 1,
            "invoke-static { v$rowRegister }, Llocal/maps/speed/car/SourcePanel;->bindSettingsRow(Landroid/view/View;)V")

    }
}
