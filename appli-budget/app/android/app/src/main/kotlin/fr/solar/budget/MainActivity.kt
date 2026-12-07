package fr.solar.budget

import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity : exigé par local_auth (empreinte digitale).
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Masque l'aperçu dans les applis récentes et bloque les captures.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "budget/secure")
            .setMethodCallHandler { call, result ->
                if (call.method == "setSecure") {
                    val on = call.arguments as? Boolean ?: true
                    runOnUiThread {
                        if (on) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        // Widget d'écran d'accueil : l'appli lui envoie le texte à afficher.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "budget/widget")
            .setMethodCallHandler { call, result ->
                if (call.method == "updateWidget") {
                    BalanceWidget.save(
                        applicationContext,
                        call.argument<String>("title") ?: "Budget",
                        call.argument<String>("amount") ?: ""
                    )
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }
}
