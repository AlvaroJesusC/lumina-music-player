package com.example.lumina_player

import android.content.ContentValues
import android.content.Context
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.MediaStore
import android.util.Log
import com.yausername.ffmpeg.FFmpeg
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLException
import com.yausername.youtubedl_android.YoutubeDLRequest
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import java.io.File
import java.io.FileInputStream
import java.util.Collections
import kotlin.coroutines.resume
import kotlin.math.roundToInt

/**
 * Puente nativo Android para extraer audio de YouTube, convertirlo a MP3 (o
 * guardarlo directamente en M4A sin recodificar para ahorrar batería) con
 * carátula/metadatos y registrarlo en MediaStore bajo `Music/Lumina/`.
 *
 * Espejo del contrato Dart: `lib/native/youtube_mp3_contract.dart` (v1).
 */
class YoutubeMp3Channel(
    private val appContext: Context,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        private const val TAG = "YoutubeMp3Channel"
        const val CONTRACT_VERSION = 1
        const val METHOD_CHANNEL_NAME = "com.example.lumina_player/youtube_mp3"
        const val PROGRESS_CHANNEL_NAME = "com.example.lumina_player/youtube_mp3_progress"
        private const val LUMINA_SUBFOLDER = "Lumina"
        private const val PROGRESS_THROTTLE_MS = 250L
    }

    private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL_NAME)
    private val progressChannel = EventChannel(messenger, PROGRESS_CHANNEL_NAME)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val ytdlMutex = Mutex()
    private val ffmpegMutex = Mutex()
    private val activeTasks = Collections.synchronizedSet(mutableSetOf<String>())
    private val cancelledTasks = Collections.synchronizedSet(mutableSetOf<String>())

    @Volatile
    private var ytdlInitialized = false

    @Volatile
    private var ffmpegInitialized = false

    @Volatile
    private var eventSink: EventChannel.EventSink? = null

    init {
        methodChannel.setMethodCallHandler(this)
        progressChannel.setStreamHandler(this)
    }

    fun dispose() {
        methodChannel.setMethodCallHandler(null)
        progressChannel.setStreamHandler(null)
        eventSink = null

        // Destruir procesos nativos activos para evitar consumo huérfano de CPU/batería.
        val tasksSnapshot = synchronized(activeTasks) { activeTasks.toList() }
        for (taskId in tasksSnapshot) {
            cancelledTasks.add(taskId)
            try {
                YoutubeDL.getInstance().destroyProcessById(taskId)
            } catch (e: Exception) {
                Log.w(TAG, "No se pudo detener proceso activo $taskId al cerrar", e)
            }
        }
        activeTasks.clear()
        scope.cancel()
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "ensureInitialized" -> handleEnsureInitialized(result)
            "fetchInfo" -> {
                val url = call.argument<String>("url")?.trim().orEmpty()
                if (url.isEmpty()) {
                    result.error("INVALID_URL", "URL vacía.", null)
                    return
                }
                handleFetchInfo(url, result)
            }
            "downloadMp3" -> {
                val url = call.argument<String>("url")?.trim().orEmpty()
                val taskId = call.argument<String>("taskId")?.trim().orEmpty()
                val bitrateKbps = call.argument<Int>("bitrateKbps") ?: 192
                val audioFormat = call.argument<String>("audioFormat")?.trim()?.lowercase() ?: "mp3"
                if (url.isEmpty() || taskId.isEmpty()) {
                    result.error("INVALID_ARGS", "Falta url o taskId.", null)
                    return
                }
                handleDownloadAudio(url, bitrateKbps, audioFormat, taskId, result)
            }
            "cancelDownload" -> {
                val taskId = call.argument<String>("taskId")?.trim().orEmpty()
                handleCancelDownload(taskId, result)
            }
            "updateEngine" -> handleUpdateEngine(result)
            else -> result.notImplemented()
        }
    }

    private suspend fun ensureYoutubeDlReady() {
        if (ytdlInitialized) return
        ytdlMutex.withLock {
            if (ytdlInitialized) return
            YoutubeDL.getInstance().init(appContext)
            ytdlInitialized = true
        }
    }

    private suspend fun ensureFfmpegReady() {
        if (ffmpegInitialized) return
        ffmpegMutex.withLock {
            if (ffmpegInitialized) return
            FFmpeg.getInstance().init(appContext)
            ffmpegInitialized = true
        }
    }

    private fun handleEnsureInitialized(result: MethodChannel.Result) {
        scope.launch {
            try {
                ensureYoutubeDlReady()
                ensureFfmpegReady()
                val version = YoutubeDL.getInstance().version(appContext) ?: ""
                replySuccess(
                    result,
                    mapOf(
                        "v" to CONTRACT_VERSION,
                        "ok" to true,
                        "version" to version,
                    ),
                )
            } catch (e: Exception) {
                Log.e(TAG, "Error inicializando motor yt-dlp/FFmpeg", e)
                replyError(result, "ENGINE_INIT_FAILED", e.message ?: "No se pudo inicializar el motor.")
            }
        }
    }

    private fun handleFetchInfo(url: String, result: MethodChannel.Result) {
        scope.launch {
            try {
                // Solo inicializamos yt-dlp (no FFmpeg) para ahorrar CPU y RAM en vistas previas.
                ensureYoutubeDlReady()
                val request = YoutubeDLRequest(url).apply {
                    addOption("--no-playlist")
                }
                val info = YoutubeDL.getInstance().getInfo(request)
                val title = info.title?.trim().orEmpty().ifEmpty { "Sin título" }
                val artist = info.uploader?.trim().orEmpty().ifEmpty { "YouTube" }
                val version = YoutubeDL.getInstance().version(appContext) ?: ""

                replySuccess(
                    result,
                    mapOf(
                        "v" to CONTRACT_VERSION,
                        "id" to (info.id ?: ""),
                        "title" to title,
                        "artist" to artist,
                        "durationSeconds" to info.duration,
                        "thumbnailUrl" to (info.thumbnail ?: ""),
                        "webpageUrl" to (info.webpageUrl ?: url),
                        "engineVersion" to version,
                    ),
                )
            } catch (e: YoutubeDLException) {
                Log.e(TAG, "Error obteniendo info de YouTube", e)
                replyError(result, "EXTRACTION_FAILED", sanitizeEngineError(e.message))
            } catch (e: Exception) {
                Log.e(TAG, "Error inesperado obteniendo info", e)
                replyError(result, "UNKNOWN", e.message ?: "Error al analizar el enlace.")
            }
        }
    }

    private fun handleDownloadAudio(
        url: String,
        bitrateKbps: Int,
        audioFormat: String,
        taskId: String,
        result: MethodChannel.Result,
    ) {
        scope.launch {
            cancelledTasks.remove(taskId)
            activeTasks.add(taskId)
            val safeTaskId = taskId.replace(Regex("[^a-zA-Z0-9_-]"), "_")
            val cacheRoot = File(appContext.cacheDir, "yt_mp3")
            val stagingDir = File(cacheRoot, safeTaskId)
            val normalizedFormat = if (audioFormat == "m4a") "m4a" else "mp3"
            val safeBitrate = when (bitrateKbps) {
                128, 192, 320 -> bitrateKbps
                else -> 192
            }

            try {
                cleanupStaleStagingDirs(cacheRoot, currentSafeTaskId = safeTaskId)

                emitProgress(taskId, "initializing", 0.0, -1, "Inicializando motor de audio...")
                ensureYoutubeDlReady()
                ensureFfmpegReady()

                if (cancelledTasks.contains(taskId)) {
                    replyError(result, "CANCELLED", "Descarga cancelada.")
                    return@launch
                }

                if (stagingDir.exists()) stagingDir.deleteRecursively()
                stagingDir.mkdirs()

                emitProgress(taskId, "downloading", 0.0, -1, "Conectando con YouTube...")

                val outputTemplate = File(stagingDir, "%(title).120B.%(ext)s").absolutePath
                val request = YoutubeDLRequest(url).apply {
                    addOption("--no-playlist")
                    if (normalizedFormat == "m4a") {
                        // Modo ahorro de batería: prioriza el flujo M4A (AAC) nativo de YouTube
                        // para evitar recodificación pesada de CPU con FFmpeg.
                        addOption("-f", "bestaudio[ext=m4a]/bestaudio")
                        addOption("-x")
                        addOption("--audio-format", "m4a")
                    } else {
                        addOption("-x")
                        addOption("--audio-format", "mp3")
                        addOption("--audio-quality", "${safeBitrate}K")
                    }
                    // Limitar a 2 hilos de FFmpeg evita picos de calor y consumo extremo en SoCs móviles.
                    addOption("--postprocessor-args", "ffmpeg:-threads 2")
                    addOption("--embed-thumbnail")
                    addOption("--convert-thumbnails", "jpg")
                    addOption("--add-metadata")
                    addOption("--no-mtime")
                    addOption("--newline")
                    addOption("-o", outputTemplate)
                }

                var convertingEmitted = false
                var lastEmitTimeMs = 0L
                var lastEmittedPercent = -1

                YoutubeDL.getInstance().execute(request, taskId) { progress, etaInSeconds, line ->
                    if (cancelledTasks.contains(taskId)) return@execute
                    val lower = line.lowercase()
                    val isPostProcessing =
                        lower.contains("[extractaudio]") ||
                            lower.contains("[thumbnailsconvertor]") ||
                            lower.contains("[embedthumbnail]") ||
                            lower.contains("[metadata]") ||
                            lower.contains("deleting original file")

                    if (isPostProcessing || convertingEmitted) {
                        if (!convertingEmitted) {
                            convertingEmitted = true
                            val message = if (normalizedFormat == "m4a") {
                                "Empaquetando M4A e incrustando carátula..."
                            } else {
                                "Convirtiendo a MP3 e incrustando carátula..."
                            }
                            emitProgress(
                                taskId = taskId,
                                stage = "converting",
                                progress = 100.0,
                                etaSeconds = -1,
                                message = message,
                            )
                        }
                    } else if (progress >= 0f) {
                        val now = SystemClock.elapsedRealtime()
                        val clamped = progress.toDouble().coerceIn(0.0, 100.0)
                        val roundedPct = clamped.roundToInt()
                        val shouldEmit =
                            roundedPct == 100 ||
                                (roundedPct != lastEmittedPercent && (now - lastEmitTimeMs) >= PROGRESS_THROTTLE_MS)
                        if (shouldEmit) {
                            lastEmitTimeMs = now
                            lastEmittedPercent = roundedPct
                            emitProgress(
                                taskId = taskId,
                                stage = "downloading",
                                progress = clamped,
                                etaSeconds = etaInSeconds.toInt(),
                                message = "Descargando audio...",
                            )
                        }
                    }
                }

                if (cancelledTasks.contains(taskId)) {
                    replyError(result, "CANCELLED", "Descarga cancelada.")
                    return@launch
                }

                val outputFile = stagingDir
                    .listFiles()
                    ?.filter {
                        it.isFile && (
                            it.extension.equals(normalizedFormat, ignoreCase = true) ||
                                it.extension.equals("mp3", ignoreCase = true) ||
                                it.extension.equals("m4a", ignoreCase = true)
                            )
                    }
                    ?.maxByOrNull { it.length() }
                    ?: throw IllegalStateException("No se generó el archivo de audio.")

                val finalExt = outputFile.extension.lowercase().ifEmpty { normalizedFormat }
                emitProgress(taskId, "saving", 100.0, 0, "Guardando en tu biblioteca...")

                val saved = saveAudioToMusicLibrary(outputFile, finalExt)
                val version = YoutubeDL.getInstance().version(appContext) ?: ""

                emitProgress(taskId, "completed", 100.0, 0, "¡Listo! Agregado a tu biblioteca.")

                replySuccess(
                    result,
                    mapOf(
                        "v" to CONTRACT_VERSION,
                        "fileName" to saved.fileName,
                        "savedPath" to saved.savedPath,
                        "mediaStoreUri" to saved.mediaStoreUri,
                        "fileSizeBytes" to saved.fileSizeBytes,
                        "bitrateKbps" to if (finalExt == "m4a") 0 else safeBitrate,
                        "audioFormat" to finalExt,
                        "engineVersion" to version,
                    ),
                )
            } catch (e: YoutubeDLException) {
                if (cancelledTasks.contains(taskId)) {
                    replyError(result, "CANCELLED", "Descarga cancelada.")
                } else {
                    Log.e(TAG, "Error en descarga yt-dlp", e)
                    replyError(result, "EXTRACTION_FAILED", sanitizeEngineError(e.message))
                }
            } catch (e: InterruptedException) {
                replyError(result, "CANCELLED", "Descarga cancelada.")
            } catch (e: SecurityException) {
                Log.e(TAG, "Error de permisos guardando audio", e)
                replyError(result, "STORAGE_WRITE_FAILED", e.message ?: "Sin permiso para guardar en Música.")
            } catch (e: Exception) {
                if (cancelledTasks.contains(taskId)) {
                    replyError(result, "CANCELLED", "Descarga cancelada.")
                } else {
                    Log.e(TAG, "Error inesperado descargando audio", e)
                    replyError(result, "UNKNOWN", e.message ?: "No se pudo completar la descarga.")
                }
            } finally {
                activeTasks.remove(taskId)
                cancelledTasks.remove(taskId)
                try {
                    stagingDir.deleteRecursively()
                } catch (_: Exception) {
                }
            }
        }
    }

    private fun cleanupStaleStagingDirs(cacheRoot: File, currentSafeTaskId: String) {
        if (!cacheRoot.exists()) return
        val activeSafeIds = synchronized(activeTasks) {
            activeTasks.map { it.replace(Regex("[^a-zA-Z0-9_-]"), "_") }.toSet()
        }
        cacheRoot.listFiles()?.forEach { child ->
            if (child.name != currentSafeTaskId && child.name !in activeSafeIds) {
                try {
                    child.deleteRecursively()
                } catch (_: Exception) {
                }
            }
        }
    }

    private fun handleCancelDownload(taskId: String, result: MethodChannel.Result) {
        if (taskId.isNotEmpty()) {
            cancelledTasks.add(taskId)
            activeTasks.remove(taskId)
            try {
                YoutubeDL.getInstance().destroyProcessById(taskId)
            } catch (e: Exception) {
                Log.w(TAG, "No se pudo destruir proceso $taskId", e)
            }
        }
        replySuccess(result, mapOf("v" to CONTRACT_VERSION, "cancelled" to true))
    }

    private fun handleUpdateEngine(result: MethodChannel.Result) {
        scope.launch {
            try {
                // Solo necesitamos yt-dlp inicializado para actualizar el binario.
                ensureYoutubeDlReady()
                val status = YoutubeDL.getInstance().updateYoutubeDL(
                    appContext,
                    YoutubeDL.UpdateChannel.STABLE,
                )
                val statusCode = when (status) {
                    YoutubeDL.UpdateStatus.DONE -> "updated"
                    YoutubeDL.UpdateStatus.ALREADY_UP_TO_DATE -> "already_up_to_date"
                    null -> "already_up_to_date"
                }
                val version = YoutubeDL.getInstance().version(appContext) ?: ""
                replySuccess(
                    result,
                    mapOf(
                        "v" to CONTRACT_VERSION,
                        "status" to statusCode,
                        "version" to version,
                    ),
                )
            } catch (e: Exception) {
                Log.e(TAG, "Error actualizando yt-dlp", e)
                replyError(result, "UPDATE_FAILED", sanitizeEngineError(e.message))
            }
        }
    }

    private data class SavedAudioInfo(
        val fileName: String,
        val savedPath: String,
        val mediaStoreUri: String,
        val fileSizeBytes: Long,
    )

    private suspend fun saveAudioToMusicLibrary(
        sourceFile: File,
        extension: String,
    ): SavedAudioInfo =
        withContext(Dispatchers.IO) {
            val cleanBaseName = sanitizeFileName(sourceFile.nameWithoutExtension)
            val safeExt = if (extension == "m4a") "m4a" else "mp3"
            val mimeType = if (safeExt == "m4a") "audio/mp4" else "audio/mpeg"
            val fileName = "$cleanBaseName.$safeExt"
            val fileSize = sourceFile.length()

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val resolver = appContext.contentResolver
                val relativePath = "${Environment.DIRECTORY_MUSIC}/$LUMINA_SUBFOLDER/"
                val values = ContentValues().apply {
                    put(MediaStore.Audio.Media.DISPLAY_NAME, fileName)
                    put(MediaStore.Audio.Media.MIME_TYPE, mimeType)
                    put(MediaStore.Audio.Media.RELATIVE_PATH, relativePath)
                    put(MediaStore.Audio.Media.IS_MUSIC, 1)
                    put(MediaStore.Audio.Media.IS_PENDING, 1)
                }

                val collection = MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
                val itemUri = resolver.insert(collection, values)
                    ?: throw IllegalStateException("No se pudo crear entrada en MediaStore.")

                try {
                    resolver.openOutputStream(itemUri)?.use { output ->
                        FileInputStream(sourceFile).use { input ->
                            input.copyTo(output)
                        }
                    } ?: throw IllegalStateException("No se pudo abrir flujo de escritura en MediaStore.")

                    val publishValues = ContentValues().apply {
                        put(MediaStore.Audio.Media.IS_PENDING, 0)
                    }
                    resolver.update(itemUri, publishValues, null, null)
                } catch (e: Exception) {
                    resolver.delete(itemUri, null, null)
                    throw e
                }

                var resolvedPath = ""
                var resolvedName = fileName
                resolver.query(
                    itemUri,
                    arrayOf(MediaStore.Audio.Media.DATA, MediaStore.Audio.Media.DISPLAY_NAME),
                    null,
                    null,
                    null,
                )?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val dataIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DATA)
                        val nameIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DISPLAY_NAME)
                        if (dataIdx >= 0) resolvedPath = cursor.getString(dataIdx) ?: ""
                        if (nameIdx >= 0) resolvedName = cursor.getString(nameIdx) ?: fileName
                    }
                }

                SavedAudioInfo(
                    fileName = resolvedName,
                    savedPath = resolvedPath,
                    mediaStoreUri = itemUri.toString(),
                    fileSizeBytes = fileSize,
                )
            } else {
                @Suppress("DEPRECATION")
                val musicRoot = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC)
                val targetDir = File(musicRoot, LUMINA_SUBFOLDER)
                if (!targetDir.exists()) targetDir.mkdirs()

                var targetFile = File(targetDir, fileName)
                var suffix = 1
                while (targetFile.exists()) {
                    targetFile = File(targetDir, "${cleanBaseName}_$suffix.$safeExt")
                    suffix++
                }

                sourceFile.copyTo(targetFile, overwrite = true)

                val scannedUri = suspendCancellableCoroutine<String> { cont ->
                    MediaScannerConnection.scanFile(
                        appContext,
                        arrayOf(targetFile.absolutePath),
                        arrayOf(mimeType),
                    ) { _, uri ->
                        if (cont.isActive) {
                            cont.resume(uri?.toString() ?: "")
                        }
                    }
                }

                SavedAudioInfo(
                    fileName = targetFile.name,
                    savedPath = targetFile.absolutePath,
                    mediaStoreUri = scannedUri,
                    fileSizeBytes = targetFile.length(),
                )
            }
        }

    private fun sanitizeFileName(raw: String): String {
        val cleaned = raw
            .replace(Regex("[\\\\/:*?\"<>|\\p{Cntrl}]"), " ")
            .replace(Regex("\\s+"), " ")
            .trim()
            .take(110)
        return cleaned.ifEmpty { "Lumina_${System.currentTimeMillis()}" }
    }

    private fun sanitizeEngineError(raw: String?): String {
        if (raw.isNullOrBlank()) return "No se pudo procesar el enlace."
        val lines = raw.lines()
            .map { it.trim() }
            .filter { it.isNotEmpty() }
        val errorLine = lines.lastOrNull { it.startsWith("ERROR:", ignoreCase = true) }
            ?: lines.lastOrNull()
            ?: raw
        return errorLine.removePrefix("ERROR:").trim().take(240)
    }

    private fun emitProgress(
        taskId: String,
        stage: String,
        progress: Double,
        etaSeconds: Int,
        message: String,
    ) {
        val payload = mapOf(
            "v" to CONTRACT_VERSION,
            "taskId" to taskId,
            "stage" to stage,
            "progress" to progress,
            "etaSeconds" to etaSeconds,
            "message" to message,
        )
        mainHandler.post {
            eventSink?.success(payload)
        }
    }

    private fun replySuccess(result: MethodChannel.Result, data: Map<String, Any?>) {
        mainHandler.post { result.success(data) }
    }

    private fun replyError(result: MethodChannel.Result, code: String, message: String) {
        mainHandler.post { result.error(code, message, null) }
    }
}
