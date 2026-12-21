package app.knockit.data

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class SupabaseParsingTest {

    @Test
    fun parseFacultyList_validAndUnknownFields_parsesCleanly() {
        val raw = """
            [
              {
                "faculty_id": "f_001",
                "faculty_name": "Dr. Anita Sharma",
                "department": "Constitutional Law",
                "building": "Law-block",
                "floor": "0",
                "room": "Moot Court (E-008)",
                "confidence": 0.94,
                "is_live": true,
                "updated_at": "2026-12-20T04:15:30Z",
                "source_device": "Pixel 8",
                "extra_ignored": 123
              },
              {
                "faculty_id": "",
                "faculty_name": "Missing ID"
              }
            ]
        """.trimIndent()

        val result = SupabaseJsonParser.parseFacultyList(raw)
        assertEquals(1, result.size)
        val item = result.first()
        assertEquals("f_001", item.facultyId)
        assertEquals("Dr. Anita Sharma", item.facultyName)
        assertEquals("Constitutional Law", item.department)
        assertEquals("Law-block", item.building)
        assertEquals("0", item.floor)
        assertEquals("Moot Court (E-008)", item.room)
        assertEquals(94, item.confidencePercent)
        assertTrue(item.isLive)
        assertEquals("Pixel 8", item.sourceDevice)
        assertEquals("Ground", item.floorLabel)
        assertEquals("AS", item.initials)
        assertTrue(item.hasLocation)
        assertEquals("Moot Court (E-008)", item.displayRoom)
    }

    @Test
    fun parseFacultyList_liveProductionNullableRowAndAvailabilityNote() {
        val raw = """
            [
              {
                "faculty_id": "prof_live_1",
                "faculty_name": "Dr. Farhan Ansari",
                "department": "Law",
                "building": null,
                "floor": null,
                "room": null,
                "confidence": 0,
                "is_live": false,
                "updated_at": "2026-12-20T08:30:00Z",
                "source_device": "android",
                "availability": "Busy",
                "note": "Back after lunch"
              }
            ]
        """.trimIndent()

        val result = SupabaseJsonParser.parseFacultyList(raw)
        assertEquals(1, result.size)
        val row = result.first()
        assertNull(row.building)
        assertNull(row.floor)
        assertNull(row.room)
        assertEquals(0, row.confidencePercent)
        assertEquals(false, row.isLive)
        assertEquals("android", row.sourceDevice)
        assertEquals("Busy", row.availabilityLabel)
        assertEquals("Back after lunch", row.noteText)
        assertEquals(false, row.hasLocation)
        assertEquals("Location hidden", row.displayRoom)
        assertEquals("Unknown", row.floorLabel)
    }

    @Test
    fun parseFacultyList_malformedOrBlank_returnsEmptyList() {
        assertTrue(SupabaseJsonParser.parseFacultyList("").isEmpty())
        assertTrue(SupabaseJsonParser.parseFacultyList("   ").isEmpty())
        assertTrue(SupabaseJsonParser.parseFacultyList("{\"not\":\"array\"}").isEmpty())
        assertTrue(SupabaseJsonParser.parseFacultyList("{broken json").isEmpty())
    }

    @Test
    fun parseRealtimeMessage_insertUpdateDelete_v2AndV1() {
        val insertV2 = """
            {
              "topic": "realtime:public:faculty_locations",
              "event": "postgres_changes",
              "payload": {
                "data": {
                  "type": "INSERT",
                  "record": {
                    "faculty_id": "f_10",
                    "faculty_name": "Prof. Rao",
                    "department": "Corporate Law",
                    "building": "Law-block",
                    "floor": "2",
                    "room": "Classroom 204",
                    "confidence": 0.91,
                    "is_live": true,
                    "updated_at": "2026-12-20T04:20:00Z",
                    "availability": "In Class",
                    "note": "Office hours at 3 PM"
                  }
                }
              }
            }
        """.trimIndent()

        val insertEvent = SupabaseJsonParser.parseRealtimeMessage(insertV2)
        assertTrue(insertEvent is RealtimeEvent.Insert)
        assertEquals("f_10", (insertEvent as RealtimeEvent.Insert).record.facultyId)
        assertEquals("Classroom 204", insertEvent.record.room)
        assertEquals("In Class", insertEvent.record.availabilityLabel)
        assertEquals("Office hours at 3 PM", insertEvent.record.noteText)

        val updateV1 = """
            {
              "topic": "realtime:public:faculty_locations",
              "event": "postgres_changes",
              "payload": {
                "type": "UPDATE",
                "record": {
                  "faculty_id": "f_10",
                  "faculty_name": "Prof. Rao",
                  "building": null,
                  "floor": null,
                  "room": null,
                  "confidence": 0.0,
                  "is_live": false,
                  "updated_at": "2026-12-20T04:25:00Z",
                  "availability": "Away",
                  "note": null
                }
              }
            }
        """.trimIndent()

        val updateEvent = SupabaseJsonParser.parseRealtimeMessage(updateV1)
        assertTrue(updateEvent is RealtimeEvent.Update)
        val updated = (updateEvent as RealtimeEvent.Update).record
        assertNull(updated.building)
        assertNull(updated.floor)
        assertNull(updated.room)
        assertEquals("Location hidden", updated.displayRoom)
        assertEquals("Away", updated.availabilityLabel)
        assertNull(updated.noteText)

        val deleteV2 = """
            {
              "topic": "realtime:public:faculty_locations",
              "event": "postgres_changes",
              "payload": {
                "data": {
                  "type": "DELETE",
                  "old_record": { "faculty_id": "f_10" }
                }
              }
            }
        """.trimIndent()

        val deleteEvent = SupabaseJsonParser.parseRealtimeMessage(deleteV2)
        assertTrue(deleteEvent is RealtimeEvent.Delete)
        assertEquals("f_10", (deleteEvent as RealtimeEvent.Delete).facultyId)
    }

    @Test
    fun parseRealtimeMessage_phxReplyOk_mapsToLiveStatus() {
        val reply = """
            {
              "topic": "realtime:public:faculty_locations",
              "event": "phx_reply",
              "payload": { "status": "ok", "response": {} }
            }
        """.trimIndent()

        val event = SupabaseJsonParser.parseRealtimeMessage(reply)
        assertEquals(RealtimeEvent.StatusChanged(ConnectionState.LIVE), event)
    }

    @Test
    fun parseRealtimeMessage_malformedOrIrrelevant_returnsNull() {
        assertNull(SupabaseJsonParser.parseRealtimeMessage(""))
        assertNull(SupabaseJsonParser.parseRealtimeMessage("{invalid"))
        assertNull(SupabaseJsonParser.parseRealtimeMessage("""{"event":"heartbeat","payload":{}}"""))
        assertNull(
            SupabaseJsonParser.parseRealtimeMessage(
                """{"event":"postgres_changes","payload":{"data":{"type":"DELETE","old_record":{}}}}""",
            ),
        )
    }

    @Test
    fun freshnessLabel_andFloorLabels_formatAccurately() {
        val baseMs = FacultyLocation.parseIsoEpochMs("2026-12-20T04:00:00Z")
        assertTrue(baseMs > 0L)

        val item = FacultyLocation(
            facultyId = "f_1",
            facultyName = "Dr. Meera Iyer",
            floor = "0",
            room = "E-013 (Library)",
            isLive = true,
            updatedAt = "2026-12-20T04:00:00Z",
        )
        assertEquals("Just now", item.freshnessLabel(baseMs + 2_000L))
        assertEquals("15s ago", item.freshnessLabel(baseMs + 15_000L))
        assertEquals("4m ago", item.freshnessLabel(baseMs + 240_000L))
        assertEquals("2h ago", item.freshnessLabel(baseMs + 7_200_000L))
        assertEquals("3d ago", item.freshnessLabel(baseMs + 259_200_000L))

        assertEquals("Ground", CampusRoomCatalog.formatFloorLabel("0"))
        assertEquals("Ground", CampusRoomCatalog.formatFloorLabel("G"))
        assertEquals("Floor 1", CampusRoomCatalog.formatFloorLabel("1"))
        assertEquals("Floor 4", CampusRoomCatalog.formatFloorLabel("4"))
        assertEquals("Floor 2", CampusRoomCatalog.formatFloorLabel("Floor 2"))
        assertEquals("Unknown", CampusRoomCatalog.formatFloorLabel(""))
    }

    @Test
    fun campusRoomCatalog_includesNewBlockWith39Rooms() {
        assertEquals(2, CampusRoomCatalog.buildings.size)
        val newBlock = CampusRoomCatalog.building("new-block")
        assertNotNull(newBlock)
        assertEquals("New-block", newBlock!!.name)
        assertEquals(5, newBlock.floors.size)
        assertEquals(39, newBlock.totalRooms)
        assertEquals(listOf("0", "1", "2", "3", "4"), newBlock.floors.map { it.code })
        assertTrue(CampusRoomCatalog.roomsForFloor("2", "New-block").contains("Mac Lab"))
        assertTrue(CampusRoomCatalog.roomsForFloor("4", "New-block").contains("F-411 (SOT Office)"))
        assertEquals("New-block", CampusRoomCatalog.normalizeBuilding("NEW-BLOCK"))
        assertTrue(CampusRoomCatalog.floorsFor("New-block").isNotEmpty())
    }

    @Test
    fun campusRoomCatalog_coversAll34RoomsAcross5Floors() {
        assertEquals(5, CampusRoomCatalog.floors.size)
        assertEquals(34, CampusRoomCatalog.totalRooms)
        assertEquals(listOf("0", "1", "2", "3", "4"), CampusRoomCatalog.floors.map { it.code })
        assertTrue(CampusRoomCatalog.roomsForFloor("0").contains("Moot Court (E-008)"))
        assertTrue(CampusRoomCatalog.roomsForFloor("0").contains("E-013 (Library)"))
        assertTrue(CampusRoomCatalog.roomsForFloor("2").contains("Classroom 204"))
        assertTrue(CampusRoomCatalog.roomsForFloor("3").contains("Computer Lab"))
        assertTrue(CampusRoomCatalog.roomsForFloor("4").contains("Seminar Hall"))
        assertNotNull(SupabaseJsonParser.encodeFacultyList(PreviewData.sampleLocations()))
    }
}
