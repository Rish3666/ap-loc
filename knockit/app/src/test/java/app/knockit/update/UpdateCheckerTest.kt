package app.knockit.update

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class UpdateCheckerTest {

    private val sampleReleasesJson = """
        [
          {
            "tag_name": "v0.0.5",
            "draft": false,
            "prerelease": false,
            "body": "Survey app release — must be ignored",
            "html_url": "https://github.com/Rish3666/ap-loc/releases/tag/v0.0.5",
            "published_at": "2026-12-19T12:00:00Z",
            "assets": [
              {
                "name": "campus-mapper-v0.0.5.apk",
                "browser_download_url": "https://example.com/campus-mapper-v0.0.5.apk",
                "size": 50000000
              }
            ]
          },
          {
            "tag_name": "pre-alpha",
            "draft": false,
            "prerelease": true,
            "body": "Old pre-alpha tag — must be ignored",
            "assets": []
          },
          {
            "tag_name": "knockit-v9.9.9",
            "draft": true,
            "prerelease": false,
            "body": "Draft — must be ignored",
            "assets": []
          },
          {
            "tag_name": "knockit-v0.0.2",
            "draft": false,
            "prerelease": false,
            "body": "## Changes\n- Added smooth liquid glass\n- Improved Realtime reconnect",
            "html_url": "https://github.com/Rish3666/ap-loc/releases/tag/knockit-v0.0.2",
            "published_at": "2026-12-20T05:00:00Z",
            "assets": [
              {
                "name": "knockit-v0.0.2.apk",
                "browser_download_url": "https://example.com/knockit-v0.0.2.apk",
                "size": 12345678
              },
              {
                "name": "knockit-v0.0.2.apk.sha256",
                "browser_download_url": "https://example.com/knockit-v0.0.2.apk.sha256",
                "size": 90
              }
            ]
          },
          {
            "tag_name": "knockit-v0.0.3-rc.1",
            "draft": false,
            "prerelease": true,
            "body": "Release candidate",
            "html_url": "https://github.com/Rish3666/ap-loc/releases/tag/knockit-v0.0.3-rc.1",
            "published_at": "2026-12-20T06:00:00Z",
            "assets": [
              {
                "name": "knockit-v0.0.3-rc.1.apk",
                "browser_download_url": "https://example.com/knockit-v0.0.3-rc.1.apk",
                "size": 12500000
              }
            ]
          }
        ]
    """.trimIndent()

    @Test
    fun parseReleases_filtersStrictlyToNonDraftKnockitTags() {
        val stableOnly = UpdateChecker.parseReleases(sampleReleasesJson, includePrereleases = false)
        assertEquals(1, stableOnly.size)
        val release = stableOnly.first()
        assertEquals("knockit-v0.0.2", release.tagName)
        assertEquals("0.0.2", release.version)
        assertEquals("knockit-v0.0.2.apk", release.apkName)
        assertEquals("https://example.com/knockit-v0.0.2.apk", release.apkUrl)
        assertEquals(12345678L, release.apkSizeBytes)
        assertEquals("https://example.com/knockit-v0.0.2.apk.sha256", release.sha256Url)
        assertTrue(release.hasDirectApk)
        assertFalse(release.isPrerelease)

        val withPre = UpdateChecker.parseReleases(sampleReleasesJson, includePrereleases = true)
        assertEquals(2, withPre.size)
        assertEquals(
            setOf("knockit-v0.0.2", "knockit-v0.0.3-rc.1"),
            withPre.map { it.tagName }.toSet(),
        )
    }

    @Test
    fun parseReleaseJson_returnsAvailableUpToDateAndErrorAppropriately() {
        val availableStable = UpdateChecker.parseReleaseJson(
            sampleReleasesJson,
            currentVersion = "0.0.1",
            includePrereleases = false,
        )
        assertTrue(availableStable is UpdateCheckResult.UpdateAvailable)
        assertEquals(
            "knockit-v0.0.2",
            (availableStable as UpdateCheckResult.UpdateAvailable).update.tagName,
        )

        val availablePre = UpdateChecker.parseReleaseJson(
            sampleReleasesJson,
            currentVersion = "0.0.2",
            includePrereleases = true,
        )
        assertTrue(availablePre is UpdateCheckResult.UpdateAvailable)
        assertEquals(
            "knockit-v0.0.3-rc.1",
            (availablePre as UpdateCheckResult.UpdateAvailable).update.tagName,
        )

        val upToDate = UpdateChecker.parseReleaseJson(
            sampleReleasesJson,
            currentVersion = "0.0.2",
            includePrereleases = false,
        )
        assertTrue(upToDate is UpdateCheckResult.UpToDate)
        assertEquals("0.0.2", (upToDate as UpdateCheckResult.UpToDate).latestVersion)

        val error = UpdateChecker.parseReleaseJson("{not json", currentVersion = "0.0.1")
        assertTrue(error is UpdateCheckResult.Error)
    }

    @Test
    fun isNewerVersion_handlesSemverAndPrereleases() {
        assertTrue(UpdateChecker.isNewerVersion("knockit-v0.0.2", "0.0.1"))
        assertTrue(UpdateChecker.isNewerVersion("knockit-v0.1.0", "0.0.9"))
        assertTrue(UpdateChecker.isNewerVersion("knockit-v1.0.0", "0.9.9"))
        assertTrue(UpdateChecker.isNewerVersion("knockit-v0.0.2", "0.0.2-rc.1"))
        assertFalse(UpdateChecker.isNewerVersion("knockit-v0.0.1", "0.0.1"))
        assertFalse(UpdateChecker.isNewerVersion("knockit-v0.0.1", "0.0.2"))
        assertFalse(UpdateChecker.isNewerVersion("knockit-v0.0.2-rc.1", "0.0.2"))
        assertFalse(UpdateChecker.isNewerVersion("invalid-tag", "0.0.1"))
    }

    @Test
    fun extractSha256_extractsLowercaseHexAndRejectsInvalid() {
        val hex = "A1B2C3D4E5F60718293A4B5C6D7E8F90112233445566778899AABBCCDDEEFF00"
        val extracted = UpdateChecker.extractSha256("$hex  knockit-v0.0.2.apk\n")
        assertNotNull(extracted)
        assertEquals(hex.lowercase(), extracted)

        assertNull(UpdateChecker.extractSha256("not-a-checksum"))
        assertNull(UpdateChecker.extractSha256("abc123"))
    }
}
