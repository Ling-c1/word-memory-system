package com.wordmem.word_memory_app

import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Flutter 侧通过 MethodChannel 调用本 Activity 的两组能力：
 *
 * 1) "wordmem/app_update" —— 【App 版本更新】
 *   · getVersionCode            → 读取本机已安装 APK 的 versionCode（longVersionCode）
 *   · canInstallPackages        → Android 8+ 是否已授予「安装未知应用」权限
 *   · openInstallPermission     → 跳转本应用的「安装未知应用」授权页
 *   · installApk(path)          → 用 FileProvider 生成 content:// URI，
 *                                 拉起系统安装器（Android 7+ 不允许 file:// 直传）
 *
 * 2) "wordmem/audio" —— 【在线发音】播放已缓存到本地的单词音频
 *   · play(path)                → MediaPlayer 播放本地 mp3
 *   · stop()                    → 停止并释放
 *   为什么不用第三方音频插件：项目只需要“播一个很小的本地 mp3”，
 *   二十几行 MediaPlayer 就够，少一个插件就少一份升级风险。
 */
class MainActivity : FlutterActivity() {

    private val channelName = "wordmem/app_update"
    private val audioChannelName = "wordmem/audio"

    /** 【在线发音】单例播放器：连点同一个/不同单词时先释放上一条，避免叠音 */
    private var player: MediaPlayer? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getVersionCode" -> result.success(currentVersionCode())
                    "canInstallPackages" -> result.success(canInstallPackages())
                    "openInstallPermission" -> {
                        openInstallPermission()
                        result.success(true)
                    }
                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("BAD_ARGS", "缺少 APK 路径", null)
                        } else {
                            try {
                                installApk(path)
                                result.success(true)
                            } catch (e: Exception) {
                                result.error("INSTALL_FAILED", e.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // 【在线发音】本地音频播放通道
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, audioChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "play" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("BAD_ARGS", "缺少音频路径", null)
                        } else {
                            try {
                                playAudio(path)
                                result.success(true)
                            } catch (e: Exception) {
                                result.error("PLAY_FAILED", e.message, null)
                            }
                        }
                    }
                    "stop" -> {
                        stopAudio()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /** 本机已安装版本的 versionCode */
    private fun currentVersionCode(): Long {
        val info = packageManager.getPackageInfo(packageName, 0)
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            info.versionCode.toLong()
        }
    }

    /** Android 8.0 起安装 APK 需要「安装未知应用」授权 */
    private fun canInstallPackages(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true
        return packageManager.canRequestPackageInstalls()
    }

    private fun openInstallPermission() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
            data = Uri.parse("package:$packageName")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(intent)
    }

    /**
     * 拉起系统安装器。
     * FileProvider 的 authority 必须与 AndroidManifest 里声明的保持一致：
     * ${applicationId}.fileprovider
     */
    private fun installApk(path: String) {
        val apk = File(path)
        if (!apk.exists()) throw IllegalStateException("安装包不存在：$path")

        val uri: Uri = FileProvider.getUriForFile(
            this,
            "$packageName.fileprovider",
            apk
        )
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(intent)
    }

    /* ==================== 【在线发音】本地音频播放 ==================== */

    /**
     * 播放本地缓存好的单词音频。
     * 单词 mp3 只有几 KB，用同步 prepare() 也不会卡界面；
     * 播完自动 release，避免长期占用音频焦点。
     */
    private fun playAudio(path: String) {
        val file = File(path)
        if (!file.exists()) throw IllegalStateException("音频文件不存在：$path")

        stopAudio()
        val mp = MediaPlayer()
        mp.setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                .build()
        )
        mp.setDataSource(path)
        mp.prepare()
        mp.setOnCompletionListener { p ->
            if (player === p) player = null
            p.release()
        }
        mp.start()
        player = mp
    }

    private fun stopAudio() {
        val p = player ?: return
        player = null
        try {
            if (p.isPlaying) p.stop()
        } catch (_: Exception) {
        }
        try {
            p.release()
        } catch (_: Exception) {
        }
    }

    override fun onDestroy() {
        stopAudio()
        super.onDestroy()
    }
}
