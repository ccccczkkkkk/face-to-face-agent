package com.wanderoel.face_agent

import android.Manifest
import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.media.audiofx.AcousticEchoCanceler
import android.media.audiofx.AutomaticGainControl
import android.media.audiofx.NoiseSuppressor
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.Base64
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import okhttp3.WebSocket
import okhttp3.WebSocketListener
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.RandomAccessFile
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.concurrent.thread
import kotlin.math.roundToInt

class AudioCaptureService : Service() {
    companion object {
        private const val ACTION_START = "face_agent.android_recording.START"
        private const val ACTION_FINALIZE = "face_agent.android_recording.FINALIZE"
        private const val ACTION_SEND = "face_agent.android_recording.SEND"
        private const val ACTION_STOP_FROM_NOTIFICATION =
            "face_agent.android_recording.STOP_FROM_NOTIFICATION"

        private const val EXTRA_ARGS_JSON = "args_json"
        private const val EXTRA_REASON = "reason"
        private const val EXTRA_PAYLOAD = "payload"

        private const val NOTIFICATION_CHANNEL_ID = "face_agent_recording"
        private const val NOTIFICATION_ID = 2402
        private const val SAMPLE_RATE = 24000
        private const val CHANNELS = 1
        private const val PCM_CHUNK_SIZE = 640

        @Volatile
        var eventListener: ((Map<String, Any?>) -> Unit)? = null

        @Volatile
        private var stateSnapshot: Map<String, Any?> = idleState()

        fun start(context: Context, argsJson: String) {
            val intent = Intent(context, AudioCaptureService::class.java).apply {
                action = ACTION_START
                putExtra(EXTRA_ARGS_JSON, argsJson)
            }
            ContextCompat.startForegroundService(context, intent)
        }

        fun requestFinalize(context: Context, reason: String) {
            val intent = Intent(context, AudioCaptureService::class.java).apply {
                action = ACTION_FINALIZE
                putExtra(EXTRA_REASON, reason)
            }
            context.startService(intent)
        }

        fun send(context: Context, payload: String) {
            val intent = Intent(context, AudioCaptureService::class.java).apply {
                action = ACTION_SEND
                putExtra(EXTRA_PAYLOAD, payload)
            }
            context.startService(intent)
        }

        fun emitSnapshot() {
            eventListener?.invoke(stateSnapshot)
        }

        private fun idleState(): Map<String, Any?> = mapOf(
            "type" to "state",
            "session_id" to "",
            "connected" to false,
            "recording" to false,
            "finalizing" to false,
            "active" to false,
        )
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val httpClient = OkHttpClient.Builder()
        .connectTimeout(3, TimeUnit.SECONDS)
        .readTimeout(0, TimeUnit.MILLISECONDS)
        .pingInterval(20, TimeUnit.SECONDS)
        .build()

    private var sessionId = ""
    private var captureId = ""
    private var notificationTitle = "Face Agent"
    private var recordingNotificationText = "Recording"
    private var finalizingNotificationText = "Finishing recording"
    private var configJson = ""
    private var wsUrls = emptyList<String>()
    private var socket: WebSocket? = null
    private var socketGeneration = 0
    private var connected = false
    private var serviceActive = false
    private var finalizing = false
    private var pendingFinalizeBeforeConnect: String? = null
    private val pendingFinalizeIds = linkedSetOf<String>()
    private var finalizeSequence = 0
    private var finalizeTimeoutGeneration = 0

    private var audioRecord: AudioRecord? = null
    private var recordThread: Thread? = null
    private val isRecording = AtomicBoolean(false)
    private var wavFile: RandomAccessFile? = null
    private var wavPath: String? = null
    private var wavDataBytes = 0L

    private var aec: AcousticEchoCanceler? = null
    private var ns: NoiseSuppressor? = null
    private var agc: AutomaticGainControl? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        ensureNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                startInForeground(recording = false)
                val rawArgs = intent.getStringExtra(EXTRA_ARGS_JSON).orEmpty()
                startSession(rawArgs)
            }
            ACTION_FINALIZE -> {
                val reason = intent.getStringExtra(EXTRA_REASON) ?: "pause_capture"
                finalizeSession(reason)
            }
            ACTION_SEND -> {
                val payload = intent.getStringExtra(EXTRA_PAYLOAD).orEmpty()
                if (payload.isNotEmpty() && connected) socket?.send(payload)
            }
            ACTION_STOP_FROM_NOTIFICATION -> finalizeSession("page_exit")
        }
        return START_NOT_STICKY
    }

    private fun startSession(rawArgs: String) {
        serviceActive = true
        try {
            val args = JSONObject(rawArgs)
            val urls = args.optJSONArray("ws_urls") ?: JSONArray()
            wsUrls = List(urls.length()) { index -> urls.optString(index) }
                .filter { it.isNotBlank() }
            configJson = args.optJSONObject("config")?.toString().orEmpty()
            sessionId = args.optString("session_id")
            captureId = args.optJSONObject("config")?.optString("capture_id").orEmpty()
            notificationTitle = args.optString("notification_title", "Face Agent")
            recordingNotificationText = args.optString(
                "recording_notification_text",
                "Recording",
            )
            finalizingNotificationText = args.optString(
                "finalizing_notification_text",
                "Finishing recording",
            )
        } catch (error: Exception) {
            emitError("config", "Invalid Android recording config", error.message)
            shutdownService()
            return
        }

        if (wsUrls.isEmpty() || configJson.isEmpty()) {
            emitError("config", "WebSocket URL or config is missing", null)
            shutdownService()
            return
        }

        closeSocket()
        stopAudioCapture()
        finalizing = false
        pendingFinalizeBeforeConnect = null
        pendingFinalizeIds.clear()
        emitState()
        connectAt(0, ++socketGeneration)
    }

    private fun connectAt(index: Int, generation: Int) {
        if (generation != socketGeneration) return
        if (index >= wsUrls.size) {
            emitError("connection", "Unable to connect to any server", null)
            shutdownService()
            return
        }

        val url = wsUrls[index]
        emitLog("Connecting to $url")
        val request = try {
            Request.Builder().url(url).build()
        } catch (error: Exception) {
            emitLog("Invalid WebSocket URL $url: ${error.message}")
            connectAt(index + 1, generation)
            return
        }

        httpClient.newWebSocket(request, object : WebSocketListener() {
            private var opened = false

            override fun onOpen(webSocket: WebSocket, response: Response) {
                if (generation != socketGeneration) {
                    webSocket.close(1000, "stale")
                    return
                }
                opened = true
                socket = webSocket
                connected = true
                webSocket.send(configJson)
                emitLog("SENT config")
                emitState()

                val queuedFinalize = pendingFinalizeBeforeConnect
                if (queuedFinalize != null) {
                    pendingFinalizeBeforeConnect = null
                    sendFinalize(queuedFinalize)
                } else if (!startAudioCapture()) {
                    emitError("audio", "Failed to start microphone recording", null)
                    shutdownService()
                }
            }

            override fun onMessage(webSocket: WebSocket, text: String) {
                if (generation != socketGeneration) return
                emit(mapOf("type" to "server_event", "payload" to text))
                handleServerMessage(text)
            }

            override fun onClosing(webSocket: WebSocket, code: Int, reason: String) {
                webSocket.close(code, reason)
            }

            override fun onClosed(webSocket: WebSocket, code: Int, reason: String) {
                if (generation != socketGeneration) return
                connected = false
                emitState()
                if (!finalizing) {
                    stopAudioCapture()
                    emitError("connection", "WebSocket closed", reason)
                    shutdownService(closeWebSocket = false)
                }
            }

            override fun onFailure(webSocket: WebSocket, error: Throwable, response: Response?) {
                if (generation != socketGeneration) return
                if (!opened) {
                    emitLog("Connect failed for $url: ${error.message}")
                    connectAt(index + 1, generation)
                    return
                }
                connected = false
                stopAudioCapture()
                emitState()
                emitError("connection", "WebSocket connection failed", error.message)
                shutdownService(closeWebSocket = false)
            }
        })
    }

    private fun handleServerMessage(text: String) {
        val message = try {
            JSONObject(text)
        } catch (_: Exception) {
            return
        }

        when (message.optString("type")) {
            "finalize_complete" -> {
                val requestId = message.optString("request_id")
                if (requestId.isNotEmpty()) {
                    pendingFinalizeIds.remove(requestId)
                } else if (pendingFinalizeIds.isNotEmpty()) {
                    pendingFinalizeIds.remove(pendingFinalizeIds.first())
                }
                if (finalizing && pendingFinalizeIds.isEmpty()) shutdownService()
            }
            "error" -> {
                if (message.optString("stage") == "stt_connection") {
                    stopAudioCapture()
                    shutdownService()
                }
            }
        }
    }

    private fun finalizeSession(reason: String) {
        finalizing = true
        stopAudioCapture()
        startInForeground(recording = false)
        emitState()

        if (!connected || socket == null) {
            pendingFinalizeBeforeConnect = reason
            if (wsUrls.isEmpty()) shutdownService()
            return
        }
        sendFinalize(reason)
    }

    private fun sendFinalize(reason: String) {
        val requestId = "android_finalize_${++finalizeSequence}"
        pendingFinalizeIds.add(requestId)
        val payload = JSONObject()
            .put("type", "finalize")
            .put("reason", reason)
            .put("request_id", requestId)
            .toString()
        if (socket?.send(payload) != true) {
            pendingFinalizeIds.remove(requestId)
            shutdownService()
            return
        }
        emitLog("SENT finalize ($reason)")

        val timeoutMs = if (reason == "page_exit") 45_000L else 10_000L
        val timeoutGeneration = ++finalizeTimeoutGeneration
        mainHandler.postDelayed({
            if (timeoutGeneration == finalizeTimeoutGeneration && finalizing) {
                emitLog("Server finalize timed out")
                shutdownService()
            }
        }, timeoutMs)
    }

    @SuppressLint("MissingPermission")
    private fun startAudioCapture(): Boolean {
        if (isRecording.get()) return true
        if (ActivityCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }

        val minBuffer = AudioRecord.getMinBufferSize(
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
        )
        if (minBuffer <= 0) return false

        val recorder = createAudioRecord(maxOf(minBuffer, 4096)) ?: return false
        if (recorder.state != AudioRecord.STATE_INITIALIZED) {
            recorder.release()
            return false
        }

        return try {
            openWavFile()
            attachAndDisableEffects(recorder.audioSessionId)
            recorder.startRecording()
            audioRecord = recorder
            isRecording.set(true)
            startInForeground(recording = true)
            emitState()

            recordThread = thread(start = true, name = "FaceAgentAudioCapture") {
                val buffer = ByteArray(PCM_CHUNK_SIZE)
                try {
                    while (isRecording.get()) {
                        val read = recorder.read(buffer, 0, buffer.size)
                        if (read <= 0) continue
                        val chunk = applyGain(buffer, read, 4.0)
                        wavFile?.write(chunk)
                        wavDataBytes += chunk.size
                        sendAudioChunk(chunk)
                    }
                } catch (error: Exception) {
                    if (isRecording.get()) {
                        emitError("audio", "Microphone recording failed", error.message)
                    }
                }
            }
            emitLog("Android background microphone started")
            true
        } catch (error: Exception) {
            recorder.release()
            closeWavFile()
            emitError("audio", "Failed to initialize microphone", error.message)
            false
        }
    }

    @SuppressLint("MissingPermission")
    private fun createAudioRecord(bufferSize: Int): AudioRecord? {
        val sources = mutableListOf<Int>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            sources.add(MediaRecorder.AudioSource.UNPROCESSED)
        }
        sources.add(MediaRecorder.AudioSource.MIC)
        sources.add(MediaRecorder.AudioSource.DEFAULT)

        for (source in sources) {
            try {
                val recorder = AudioRecord(
                    source,
                    SAMPLE_RATE,
                    AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT,
                    bufferSize,
                )
                if (recorder.state == AudioRecord.STATE_INITIALIZED) return recorder
                recorder.release()
            } catch (_: Exception) {
            }
        }
        return null
    }

    private fun stopAudioCapture() {
        if (!isRecording.getAndSet(false) && audioRecord == null) return
        try {
            audioRecord?.stop()
        } catch (_: Exception) {
        }
        try {
            recordThread?.join(500)
        } catch (_: Exception) {
        }
        recordThread = null
        releaseEffects()
        try {
            audioRecord?.release()
        } catch (_: Exception) {
        }
        audioRecord = null
        val completedPath = closeWavFile()
        if (completedPath != null) emitLog("Android microphone saved: $completedPath")
        emitState()
    }

    private fun sendAudioChunk(chunk: ByteArray) {
        if (!connected) return
        val payload = JSONObject()
            .put("type", "audio_chunk")
            .put("source", "user_mic")
            .put("format", "pcm16")
            .put("sample_rate", SAMPLE_RATE)
            .put("channels", CHANNELS)
            .put("capture_id", captureId)
            .put("data", Base64.encodeToString(chunk, Base64.NO_WRAP))
            .toString()
        if (socket?.send(payload) != true) {
            emitError("connection", "Failed to send microphone audio", null)
        }
    }

    private fun applyGain(input: ByteArray, length: Int, gain: Double): ByteArray {
        val output = input.copyOf(length)
        var index = 0
        while (index + 1 < output.size) {
            val raw = (output[index].toInt() and 0xff) or (output[index + 1].toInt() shl 8)
            val sample = raw.toShort().toInt()
            val amplified = (sample * gain).roundToInt().coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt())
            output[index] = (amplified and 0xff).toByte()
            output[index + 1] = ((amplified shr 8) and 0xff).toByte()
            index += 2
        }
        return output
    }

    private fun openWavFile() {
        val parent = File(
            getExternalFilesDir(Environment.DIRECTORY_DOCUMENTS) ?: filesDir,
            "FaceAgentAudio",
        )
        parent.mkdirs()
        val suffix = captureId.ifBlank { System.currentTimeMillis().toString() }
        val file = File(parent, "native_mic_$suffix.wav")
        wavPath = file.absolutePath
        wavDataBytes = 0
        wavFile = RandomAccessFile(file, "rw").apply {
            setLength(0)
            write(ByteArray(44))
        }
    }

    private fun closeWavFile(): String? {
        val file = wavFile ?: return null
        val path = wavPath
        try {
            file.seek(0)
            file.write(wavHeader(wavDataBytes))
        } catch (_: Exception) {
        }
        try {
            file.close()
        } catch (_: Exception) {
        }
        wavFile = null
        wavPath = null
        wavDataBytes = 0
        return path
    }

    private fun wavHeader(dataBytes: Long): ByteArray {
        val header = ByteArray(44)
        fun text(offset: Int, value: String) {
            value.toByteArray(Charsets.US_ASCII).copyInto(header, offset)
        }
        fun int16(offset: Int, value: Int) {
            header[offset] = (value and 0xff).toByte()
            header[offset + 1] = ((value shr 8) and 0xff).toByte()
        }
        fun int32(offset: Int, value: Long) {
            for (index in 0..3) header[offset + index] = ((value shr (8 * index)) and 0xff).toByte()
        }

        val byteRate = SAMPLE_RATE * CHANNELS * 2L
        text(0, "RIFF")
        int32(4, 36 + dataBytes)
        text(8, "WAVE")
        text(12, "fmt ")
        int32(16, 16)
        int16(20, 1)
        int16(22, CHANNELS)
        int32(24, SAMPLE_RATE.toLong())
        int32(28, byteRate)
        int16(32, CHANNELS * 2)
        int16(34, 16)
        text(36, "data")
        int32(40, dataBytes)
        return header
    }

    private fun attachAndDisableEffects(audioSessionId: Int) {
        releaseEffects()
        try {
            if (AcousticEchoCanceler.isAvailable()) {
                aec = AcousticEchoCanceler.create(audioSessionId)?.apply { enabled = false }
            }
        } catch (_: Exception) {
        }
        try {
            if (NoiseSuppressor.isAvailable()) {
                ns = NoiseSuppressor.create(audioSessionId)?.apply { enabled = false }
            }
        } catch (_: Exception) {
        }
        try {
            if (AutomaticGainControl.isAvailable()) {
                agc = AutomaticGainControl.create(audioSessionId)?.apply { enabled = false }
            }
        } catch (_: Exception) {
        }
    }

    private fun releaseEffects() {
        try { aec?.release() } catch (_: Exception) {}
        try { ns?.release() } catch (_: Exception) {}
        try { agc?.release() } catch (_: Exception) {}
        aec = null
        ns = null
        agc = null
    }

    private fun startInForeground(recording: Boolean) {
        val notification = buildNotification(recording)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun buildNotification(recording: Boolean): Notification {
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
            ?: Intent(this, MainActivity::class.java)
        launchIntent.flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
        val immutableFlag = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_IMMUTABLE
        } else {
            0
        }
        val contentIntent = PendingIntent.getActivity(
            this,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or immutableFlag,
        )
        val stopIntent = Intent(this, AudioCaptureService::class.java).apply {
            action = ACTION_STOP_FROM_NOTIFICATION
        }
        val stopPendingIntent = PendingIntent.getService(
            this,
            1,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or immutableFlag,
        )

        return NotificationCompat.Builder(this, NOTIFICATION_CHANNEL_ID)
            .setSmallIcon(applicationInfo.icon)
            .setContentTitle(notificationTitle)
            .setContentText(if (recording) recordingNotificationText else finalizingNotificationText)
            .setContentIntent(contentIntent)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .addAction(0, getString(android.R.string.cancel), stopPendingIntent)
            .build()
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (manager.getNotificationChannel(NOTIFICATION_CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            NOTIFICATION_CHANNEL_ID,
            "Face Agent recording",
            NotificationManager.IMPORTANCE_LOW,
        )
        channel.description = "Background microphone recording status"
        manager.createNotificationChannel(channel)
    }

    private fun emitState() {
        val state = mapOf(
            "type" to "state",
            "session_id" to sessionId,
            "connected" to connected,
            "recording" to isRecording.get(),
            "finalizing" to finalizing,
            "active" to serviceActive,
        )
        stateSnapshot = state
        emit(state)
    }

    private fun emitLog(message: String) {
        emit(mapOf("type" to "log", "message" to message, "session_id" to sessionId))
    }

    private fun emitError(stage: String, message: String, reason: String?) {
        emit(
            mapOf(
                "type" to "service_error",
                "stage" to stage,
                "message" to message,
                "reason" to reason,
                "session_id" to sessionId,
            ),
        )
    }

    private fun emit(event: Map<String, Any?>) {
        mainHandler.post { eventListener?.invoke(event) }
    }

    private fun closeSocket() {
        connected = false
        socket?.close(1000, "client closing")
        socket = null
    }

    private fun shutdownService(closeWebSocket: Boolean = true) {
        finalizeTimeoutGeneration++
        socketGeneration++
        stopAudioCapture()
        if (closeWebSocket) closeSocket() else socket = null
        connected = false
        finalizing = false
        serviceActive = false
        pendingFinalizeIds.clear()
        pendingFinalizeBeforeConnect = null
        emitState()
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        socketGeneration++
        shutdownService()
        httpClient.dispatcher.executorService.shutdown()
        httpClient.connectionPool.evictAll()
        super.onDestroy()
    }
}
