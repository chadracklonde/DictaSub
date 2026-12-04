package dev.dictasub.dictasub

import dev.dictasub.dictasub.onde.OndeAndroid
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Extraction de la forme d'onde (non vérifiée sur appareil).
        OndeAndroid.enregistrer(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
    }
}
