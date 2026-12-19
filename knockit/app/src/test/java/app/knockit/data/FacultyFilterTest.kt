package app.knockit.data

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class FacultyFilterTest {

    private val items = listOf(
        FacultyLocation(
            facultyId = "f1",
            facultyName = "Dr. Kavita Rao",
            department = "Constitutional Law",
            building = "Law-block",
            floor = "0",
            room = "Moot Court (E-008)",
            confidence = 0.95,
            isLive = true,
            updatedAt = "2026-12-20T04:10:00Z",
        ),
        FacultyLocation(
            facultyId = "f2",
            facultyName = "Prof. Arjun Nair",
            department = "Corporate Law",
            building = "Law-block",
            floor = "2",
            room = "Classroom 204",
            confidence = 0.89,
            isLive = true,
            updatedAt = "2026-12-20T04:12:00Z",
        ),
        FacultyLocation(
            facultyId = "f3",
            facultyName = "Dr. Sneha Verma",
            department = "Criminal Law",
            building = "Law-block",
            floor = "3",
            room = "Computer Lab",
            confidence = 0.82,
            isLive = false,
            updatedAt = "2026-12-20T03:00:00Z",
        ),
        FacultyLocation(
            facultyId = "f4",
            facultyName = "Prof. Rohan Kulkarni",
            department = "Arbitration",
            building = "Law-block",
            floor = "3",
            room = "Language Lab & Arbitration Centre",
            confidence = 0.92,
            isLive = true,
            updatedAt = "2026-12-20T04:15:00Z",
        ),
    )

    @Test
    fun searchMatchesNameDepartmentRoomBuildingAndFloor_caseInsensitive() {
        assertEquals(
            listOf("f1"),
            FacultyFiltering.filterAndSort(items, "kavita", FloorFilter.ALL, emptySet()).map { it.facultyId },
        )
        assertEquals(
            listOf("f2"),
            FacultyFiltering.filterAndSort(items, "CORPORATE", FloorFilter.ALL, emptySet()).map { it.facultyId },
        )
        assertEquals(
            listOf("f3"),
            FacultyFiltering.filterAndSort(items, "computer lab", FloorFilter.ALL, emptySet()).map { it.facultyId },
        )
        assertEquals(
            listOf("f1"),
            FacultyFiltering.filterAndSort(items, "ground", FloorFilter.ALL, emptySet()).map { it.facultyId },
        )
        assertEquals(
            4,
            FacultyFiltering.filterAndSort(items, "law-block", FloorFilter.ALL, emptySet()).size,
        )
        assertTrue(
            FacultyFiltering.filterAndSort(items, "nonexistent", FloorFilter.ALL, emptySet()).isEmpty(),
        )
    }

    @Test
    fun floorFilterPills_filterExactFloors() {
        assertEquals(
            listOf("f1"),
            FacultyFiltering.filterAndSort(items, "", FloorFilter.GROUND, emptySet()).map { it.facultyId },
        )
        assertEquals(
            listOf("f2"),
            FacultyFiltering.filterAndSort(items, "", FloorFilter.F2, emptySet()).map { it.facultyId },
        )
        assertEquals(
            listOf("f4", "f3"),
            FacultyFiltering.filterAndSort(items, "", FloorFilter.F3, emptySet()).map { it.facultyId },
        )
        assertTrue(
            FacultyFiltering.filterAndSort(items, "", FloorFilter.F4, emptySet()).isEmpty(),
        )
    }

    @Test
    fun sortingPlacesPinnedFirstThenLiveThenMostRecent() {
        val sorted = FacultyFiltering.filterAndSort(
            items = items,
            query = "",
            floorFilter = FloorFilter.ALL,
            pinnedIds = setOf("f3"), // offline, oldest, but pinned -> must come first!
        )
        assertEquals(listOf("f3", "f4", "f2", "f1"), sorted.map { it.facultyId })
    }

    @Test
    fun previewData_populatesRealisticLawBlockRowsAcrossFloors() {
        val sample = PreviewData.sampleLocations(1_766_200_000_000L)
        assertTrue(sample.isNotEmpty())
        val floorsPresent = sample.map { it.floor }.toSet()
        assertTrue(floorsPresent.containsAll(setOf("0", "1", "2", "3", "4")))
        assertTrue(sample.all { it.building == CampusRoomCatalog.BUILDING_NAME })
    }
}
