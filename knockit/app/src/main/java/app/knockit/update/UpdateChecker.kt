package app.knockit.update

import app.knockit.BuildConfig
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.longOrNull
import okhttp3.OkHttpClient
import okhttp3.Request
import java.util.concurrent.TimeUnit

data class AppUpdate(
    val tagName: String,
    val version: String,
    val apkUrl: String?,
    val apkName: String?,
    val apkSizeBytes: Long?,
    val sha256Url: String?,
    val releaseNotes: String,
    val htmlUrl: String,
    val publishedAt: String,
    val isPrerelease: Boolean,
) {
    /** True when the release includes a direct APK asset for in-app installation. */
    val hasDirectApk: Boolean get() = !apkUrl.isNullOrBlank()
}

sealed interface UpdateCheckResult {
    data class UpdateAvailable(val update: AppUpdate) : UpdateCheckResult
    data class UpToDate(val currentVersion: String, val latestVersion: String? = null) : UpdateCheckResult
    data class Error(val message: String, val cause: Throwable? = null) : UpdateCheckResult
}

/**
 * Checks GitHub Releases for `knockit-v*` tags on `Rish3666/ap-loc`.
 * Non-PinWhere tags (e.g., survey app `v0.0.x` or `pre-alpha`) and drafts are strictly ignored.
 */
object UpdateChecker {
    val repo: String get() = BuildConfig.GITHUB_REPO.ifBlank { "Rish3666/ap-loc" }
    val tagPrefix: String get() = BuildConfig.RELEASE_TAG_PREFIX.ifBlank { "knockit-v" }

    val RELEASES_API_URL: String get() = "https://api.github.com/repos/$repo/releases?per_page=100"
    val RELEASES_PAGE_URL: String get() = "https://github.com/$repo/releases"

    private const val USER_AGENT = "pinwhere-Android"
    private val SHA256_REGEX = Regex("""\b([0-9a-fA-F]{64})\b""")
    private val SEMVER_REGEX = Regex(
        """^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?(?:\+[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?$""",
    )

    private val json = Json { ignoreUnknownKeys = true }

    private val client: OkHttpClient by lazy {
        OkHttpClient.Builder()
            .connectTimeout(10, TimeUnit.SECONDS)
            .readTimeout(15, TimeUnit.SECONDS)
            .writeTimeout(10, TimeUnit.SECONDS)
            .callTimeout(15, TimeUnit.SECONDS)
            .followRedirects(true)
            .followSslRedirects(true)
            .build()
    }

    suspend fun checkForUpdate(
        currentVersion: String = BuildConfig.VERSION_NAME,
        includePrereleases: Boolean = true,
    ): UpdateCheckResult = withContext(Dispatchers.IO) {
        try {
            val request = Request.Builder()
                .url(RELEASES_API_URL)
                .header("Accept", "application/vnd.github+json")
                .header("User-Agent", USER_AGENT)
                .build()

            client.newCall(request).execute().use { response ->
                if (!response.isSuccessful) {
                    return@withContext UpdateCheckResult.Error(
                        message = when (response.code) {
                            403, 429 -> "GitHub rate limit reached. Try again shortly."
                            404 -> "Releases page not found."
                            else -> "Couldn't check for updates (HTTP ${response.code})."
                        },
                    )
                }
                val body = response.body?.string()
                    ?: return@withContext UpdateCheckResult.Error("Empty response from GitHub.")
                parseReleaseJson(body, currentVersion, includePrereleases)
            }
        } catch (t: Throwable) {
            UpdateCheckResult.Error(
                message = "Couldn't reach GitHub. Check your connection.",
                cause = t,
            )
        }
    }

    /**
     * Parses a GitHub `/releases` JSON array string and determines whether a newer `knockit-v*`
     * release is available compared to [currentVersion].
     */
    fun parseReleaseJson(
        jsonArray: String,
        currentVersion: String,
        includePrereleases: Boolean = true,
    ): UpdateCheckResult {
        val releases = try {
            parseReleases(jsonArray, includePrereleases)
        } catch (t: Throwable) {
            return UpdateCheckResult.Error("Couldn't read release data.", cause = t)
        }

        val latest = releases.maxWithOrNull { a, b -> compareVersions(a.version, b.version) }
            ?: return UpdateCheckResult.UpToDate(currentVersion = normalizeVersion(currentVersion), latestVersion = null)

        return if (isNewerVersion(latest.tagName, currentVersion)) {
            UpdateCheckResult.UpdateAvailable(latest)
        } else {
            UpdateCheckResult.UpToDate(
                currentVersion = normalizeVersion(currentVersion),
                latestVersion = latest.version,
            )
        }
    }

    /**
     * Extracts all non-draft `knockit-v*` releases from a GitHub `/releases` JSON array string.
     */
    fun parseReleases(
        jsonArray: String,
        includePrereleases: Boolean = true,
    ): List<AppUpdate> {
        val root = json.parseToJsonElement(jsonArray) as? JsonArray ?: return emptyList()
        val prefix = tagPrefix

        return root.mapNotNull { element ->
            val obj = element as? JsonObject ?: return@mapNotNull null
            val tag = obj.str("tag_name") ?: return@mapNotNull null
            if (!tag.startsWith(prefix)) return@mapNotNull null
            if (obj.bool("draft") == true) return@mapNotNull null
            val isPrerelease = obj.bool("prerelease") == true
            if (isPrerelease && !includePrereleases) return@mapNotNull null

            val version = tag.removePrefix(prefix)
            if (parseSemVer(version) == null) return@mapNotNull null

            val assets = (obj["assets"] as? JsonArray)
                ?.mapNotNull { it as? JsonObject }
                .orEmpty()

            val apkAsset = assets.firstOrNull { asset ->
                asset.str("name")?.endsWith(".apk", ignoreCase = true) == true
            }
            val apkName = apkAsset?.str("name")
            val apkUrl = apkAsset?.str("browser_download_url")?.takeIf(String::isNotBlank)
            val apkSizeBytes = apkAsset?.long("size")?.takeIf { it > 0L }

            val sha256Asset = apkName?.let { name ->
                assets.firstOrNull { it.str("name").equals("$name.sha256", ignoreCase = true) }
            } ?: assets.firstOrNull { asset ->
                asset.str("name")?.endsWith(".sha256", ignoreCase = true) == true
            }
            val sha256Url = sha256Asset?.str("browser_download_url")?.takeIf(String::isNotBlank)

            AppUpdate(
                tagName = tag,
                version = version,
                apkUrl = apkUrl,
                apkName = apkName,
                apkSizeBytes = apkSizeBytes,
                sha256Url = sha256Url,
                releaseNotes = formatReleaseNotes(obj.str("body")),
                htmlUrl = obj.str("html_url").orEmpty().ifBlank { RELEASES_PAGE_URL },
                publishedAt = obj.str("published_at").orEmpty(),
                isPrerelease = isPrerelease,
            )
        }
    }

    /**
     * Returns true when [remote] represents a strictly newer semver than [local].
     * Accepts `knockit-v1.2.3`, `v1.2.3`, or `1.2.3` forms.
     */
    fun isNewerVersion(remote: String, local: String): Boolean {
        val remoteVer = parseSemVer(normalizeVersion(remote)) ?: return false
        val localVer = parseSemVer(normalizeVersion(local)) ?: return false
        return compareSemVer(remoteVer, localVer) > 0
    }

    /**
     * Extracts the first valid 64-character lowercase hexadecimal SHA-256 digest from text
     * such as `e3b0c44...  knockit-v0.0.2.apk`.
     */
    fun extractSha256(text: String): String? =
        SHA256_REGEX.find(text.trim())?.groupValues?.get(1)?.lowercase()

    /**
     * Cleans markdown release notes for crisp mobile display while preserving readable bullets.
     */
    fun formatReleaseNotes(body: String?): String {
        val lines = body.orEmpty()
            .replace("\r\n", "\n")
            .replace(Regex("""\[(.*?)\]\([^)]*\)"""), "$1")
            .replace(Regex("""<[^>]*>"""), "")
            .lines()
            .map { raw ->
                val trimmed = raw.trim()
                when {
                    trimmed.isBlank() -> ""
                    trimmed.startsWith("#") -> trimmed.trimStart('#').trim()
                    trimmed.startsWith("- ") || trimmed.startsWith("* ") || trimmed.startsWith("+ ") ->
                        "• ${trimmed.drop(2).trim()}"
                    else -> trimmed
                }
            }
            .map { line ->
                line.replace("`", "")
                    .replace("**", "")
                    .replace("__", "")
                    .trim()
            }

        val cleaned = lines
            .joinToString("\n")
            .replace(Regex("""\n{3,}"""), "\n\n")
            .trim()

        return cleaned.ifBlank { "Bug fixes and improvements." }
    }

    internal fun normalizeVersion(raw: String): String =
        raw.trim()
            .removePrefix(tagPrefix)
            .removePrefix("v")
            .removePrefix("V")

    internal fun compareVersions(a: String, b: String): Int {
        val pa = parseSemVer(normalizeVersion(a))
        val pb = parseSemVer(normalizeVersion(b))
        return when {
            pa == null && pb == null -> 0
            pa == null -> -1
            pb == null -> 1
            else -> compareSemVer(pa, pb)
        }
    }

    private data class SemVer(
        val major: Long,
        val minor: Long,
        val patch: Long,
        val prerelease: List<String>,
    )

    private fun parseSemVer(raw: String): SemVer? {
        val match = SEMVER_REGEX.matchEntire(raw.trim()) ?: return null
        val major = match.groupValues[1].toLongOrNull() ?: return null
        val minor = match.groupValues[2].toLongOrNull() ?: return null
        val patch = match.groupValues[3].toLongOrNull() ?: return null
        val pre = match.groupValues[4].takeIf(String::isNotEmpty)?.split('.').orEmpty()
        return SemVer(major, minor, patch, pre)
    }

    private fun compareSemVer(a: SemVer, b: SemVer): Int {
        compareValuesBy(a, b, SemVer::major, SemVer::minor, SemVer::patch)
            .takeIf { it != 0 }?.let { return it }

        val aPre = a.prerelease
        val bPre = b.prerelease
        if (aPre.isEmpty() && bPre.isEmpty()) return 0
        if (aPre.isEmpty()) return 1   // stable > prerelease
        if (bPre.isEmpty()) return -1

        val count = minOf(aPre.size, bPre.size)
        for (i in 0 until count) {
            val ai = aPre[i].toLongOrNull()
            val bi = bPre[i].toLongOrNull()
            val cmp = when {
                ai != null && bi != null -> ai.compareTo(bi)
                ai != null -> -1 // numeric < non-numeric per SemVer 2.0.0
                bi != null -> 1
                else -> aPre[i].compareTo(bPre[i])
            }
            if (cmp != 0) return cmp
        }
        return aPre.size.compareTo(bPre.size)
    }

    private fun JsonObject.str(key: String): String? =
        (this[key] as? JsonPrimitive)?.takeIf { it.isString }?.content

    private fun JsonObject.bool(key: String): Boolean? =
        (this[key] as? JsonPrimitive)?.booleanOrNull

    private fun JsonObject.long(key: String): Long? =
        (this[key] as? JsonPrimitive)?.longOrNull
}
