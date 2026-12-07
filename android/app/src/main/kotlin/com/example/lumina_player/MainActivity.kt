package com.example.lumina_player

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : AudioServiceActivity() {
    private var youtubeMp3Channel: YoutubeMp3Channel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        youtubeMp3Channel = YoutubeMp3Channel(
            appContext = applicationContext,
            messenger = flutterEngine.dartExecutor.binaryMessenger,
        )
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        youtubeMp3Channel?.dispose()
        youtubeMp3Channel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
