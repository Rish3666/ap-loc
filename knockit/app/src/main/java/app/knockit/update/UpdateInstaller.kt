package app.knockit.update

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.flowOn
import okhttp3.OkHttpClient
import okhttp3.Request
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.TimeUnit

sealed interface InstallProgress {
    data object Idle : InstallProgress
    data class Downloading(
        val bytesDownloaded: Long,
        val totalBytes: Long?,
        val fraction: Float?,
    ) : InstallProgress
    data object Verifying : InstallProgress
    data class NeedsInstallPermission(val file: File) : InstallProgress
    data class ReadyToInstall(val file: File) : InstallProgress
    data class Failed(val message: String, val fallbackUrl: String? = null) : InstallProgress
}

/**
 * Streams a release APK into `cacheDir/updates/`, verifies optional SHA-256 checksum,
 * checks unknown-sources permission, and launches Android's package installer via FileProvider.
 */
object UpdateInstaller {
    private const val UPDATES_DIR = "updates"
    private const val USER_AGENT = "pinwhere-Android"
    private const val BUFFER_BYTES = 64 * 1024

    private val client: OkHttpClient by lazy {
        OkHttpClient.Builder()
            .connectTimeout(15, TimeUnit.SECONDS)
            .readTimeout(30, TimeUnit.SECONDS)
            .followRedirects(true)
            .followSslRedirects(true)
            .build()
    }

    fun downloadAndPrepare(context: Context, update: AppUpdate): Flow<InstallProgress> = flow {
        val apkUrl = update.apkUrl?.takeIf(String::isNotBlank)
        if (apkUrl == null) {
            emit(InstallProgress.Failed("No APK is attached to this release.", update.htmlUrl))
            return@flow
        }

        val updatesDir = File(context.cacheDir, UPDATES_DIR).apply { mkdirs() }
        updatesDir.listFiles()?.forEach { it.delete() }

        val safeName = sanitizeApkFileName(update.apkName, update.tagName)
        val targetFile = File(updatesDir, safeName)
        val partFile = File(updatesDir, "$safeName.part")

        try {
            emit(InstallProgress.Downloading(bytesDownloaded = 0L, totalBytes = update.apkSizeBytes, fraction = update.apkSizeBytes?.let { 0f }))

            val request = Request.Builder()
                .url(apkUrl)
                .header("User-Agent", USER_AGENT)
                .build()

            client.newCall(request).execute().use { response ->
                if (!response.isSuccessful) {
                    emit(InstallProgress.Failed("GitHub returned HTTP ${response.code}.", update.htmlUrl))
                    return@flow
                }
                val body = response.body
                if (body == null) {
                    emit(InstallProgress.Failed("The downloaded file was empty.", update.htmlUrl))
                    return@flow
                }

                val totalBytes = body.contentLength().takeIf { it > 0L } ?: update.apkSizeBytes
                body.byteStream().use { input ->
                    partFile.outputStream().use { output ->
                        val buffer = ByteArray(BUFFER_BYTES)
                        var downloaded = 0L
                        var lastPercent = -1
                        var lastEmittedBytes = 0L

                        while (true) {
                            currentCoroutineContext().ensureActive()
                            val read = input.read(buffer)
                            if (read < 0) break
                            output.write(buffer, 0, read)
                            downloaded += read

                            val fraction = totalBytes?.let { (downloaded.toFloat() / it.toFloat()).coerceIn(0f, 1f) }
                            val percent = fraction?.let { (it * 100f).toInt() }
                            val shouldEmit = when {
                                percent != null -> percent != lastPercent || (downloaded - lastEmittedBytes) >= 256 * 1024
                                else -> (downloaded - lastEmittedBytes) >= 128 * 1024
                            }
                            if (shouldEmit) {
                                lastPercent = percent ?: -1
                                lastEmittedBytes = downloaded
                                emit(InstallProgress.Downloading(downloaded, totalBytes, fraction))
                            }
                        }

                        emit(InstallProgress.Downloading(downloaded, totalBytes, totalBytes?.let { 1f }))
                    }
                }
            }

            if (!partFile.exists() || partFile.length() == 0L) {
                partFile.delete()
                emit(InstallProgress.Failed("The downloaded file was empty.", update.htmlUrl))
                return@flow
            }

            if (targetFile.exists()) targetFile.delete()
            if (!partFile.renameTo(targetFile)) {
                partFile.delete()
                emit(InstallProgress.Failed("Couldn't save the update package.", update.htmlUrl))
                return@flow
            }

            val shaUrl = update.sha256Url?.takeIf(String::isNotBlank)
            if (shaUrl != null) {
                emit(InstallProgress.Verifying)
                val expectedSha = fetchExpectedSha256(shaUrl)
                if (expectedSha == null) {
                    targetFile.delete()
                    emit(InstallProgress.Failed("Couldn't verify the update checksum.", update.htmlUrl))
                    return@flow
                }
                if (!verifySha256(targetFile, expectedSha)) {
                    targetFile.delete()
                    emit(InstallProgress.Failed("Checksum mismatch. Please download from GitHub.", update.htmlUrl))
                    return@flow
                }
            }

            if (canRequestPackageInstalls(context)) {
                emit(InstallProgress.ReadyToInstall(targetFile))
            } else {
                emit(InstallProgress.NeedsInstallPermission(targetFile))
            }
        } catch (ce: CancellationException) {
            partFile.delete()
            throw ce
        } catch (_: Throwable) {
            partFile.delete()
            emit(InstallProgress.Failed("Download failed. Check your connection.", update.htmlUrl))
        }
    }.flowOn(Dispatchers.IO)

    fun canRequestPackageInstalls(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
            context.packageManager.canRequestPackageInstalls()

    fun installPermissionIntent(context: Context): Intent =
        Intent(
            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
            Uri.fromParts("package", context.packageName, null),
        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)

    fun openInstallPermission(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true
        val scoped = runCatching {
            context.startActivity(installPermissionIntent(context))
            true
        }.getOrDefault(false)
        if (scoped) return true
        // Fallback for OEM ROMs that reject the package-scoped URI.
        return runCatching {
            context.startActivity(
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
            true
        }.getOrDefault(false)
    }

    /**
     * Hands the verified APK to Android's system package installer via FileProvider.
     */
    fun installApk(context: Context, apkFile: File): Boolean = runCatching {
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", apkFile)
        val intent = Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, "application/vnd.android.package-archive")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(intent)
        true
    }.getOrDefault(false)

    /**
     * Opens the GitHub Release page in the user's default browser as a redirect/fallback.
     */
    fun openReleasePage(
        context: Context,
        htmlUrl: String = UpdateChecker.RELEASES_PAGE_URL,
    ): Boolean = runCatching {
        val uri = Uri.parse(htmlUrl)
        if (uri.scheme != "https" && uri.scheme != "http") return@runCatching false
        val intent = Intent(Intent.ACTION_VIEW, uri).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(intent)
        true
    }.getOrDefault(false)

    fun verifySha256(file: File, expectedHex: String): Boolean {
        val normalized = UpdateChecker.extractSha256(expectedHex) ?: return false
        return computeSha256(file).equals(normalized, ignoreCase = true)
    }

    fun computeSha256(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buffer = ByteArray(BUFFER_BYTES)
            while (true) {
                val read = input.read(buffer)
                if (read < 0) break
                digest.update(buffer, 0, read)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    internal fun sanitizeApkFileName(rawName: String?, tagName: String): String {
        val fallback = "${tagName.replace(Regex("[^A-Za-z0-9._-]"), "-")}.apk"
        val base = rawName?.trim()
            ?.takeIf { it.isNotEmpty() }
            ?.let { File(it).name }
            ?.replace(Regex("[^A-Za-z0-9._-]"), "-")
            ?.takeIf { it.isNotEmpty() && it != "." && it != ".." }
            ?: fallback
        return if (base.endsWith(".apk", ignoreCase = true)) base else "$base.apk"
    }

    private fun fetchExpectedSha256(url: String): String? = runCatching {
        val request = Request.Builder()
            .url(url)
            .header("User-Agent", USER_AGENT)
            .build()
        client.newCall(request).execute().use { response ->
            if (!response.isSuccessful) return@use null
            val text = response.body?.string() ?: return@use null
            UpdateChecker.extractSha256(text)
        }
    }.getOrNull()
}
