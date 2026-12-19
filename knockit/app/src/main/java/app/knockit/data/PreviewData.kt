package app.knockit.data

import java.time.Instant

/**
 * Sample Law-block faculty locations shown ONLY when Preview mode is explicitly enabled.
 * Uses real mapped Law-block rooms across floors 0-4.
 */
object PreviewData {
    fun sampleLocations(nowMs: Long = System.currentTimeMillis()): List<FacultyLocation> {
        fun isoAgo(secondsAgo: Long): String = Instant.ofEpochMilli(nowMs - secondsAgo * 1000L).toString()

        return listOf(
            FacultyLocation(
                facultyId = "preview-1",
                facultyName = "Dr. Ananya Rao",
                department = "Constitutional Law",
                building = "Law-block",
                floor = "0",
                room = "Moot Court (E-008)",
                confidence = 0.96,
                isLive = true,
                updatedAt = isoAgo(18),
                sourceDevice = "Preview",
            ),
            FacultyLocation(
                facultyId = "preview-2",
                facultyName = "Prof. Vikram Mehta",
                department = "Corporate Law",
                building = "Law-block",
                floor = "2",
                room = "Classroom 204",
                confidence = 0.93,
                isLive = true,
                updatedAt = isoAgo(42),
                sourceDevice = "Preview",
            ),
            FacultyLocation(
                facultyId = "preview-3",
                facultyName = "Dr. Kavya Nair",
                department = "Legal Research",
                building = "Law-block",
                floor = "0",
                room = "E-013 (Library)",
                confidence = 0.89,
                isLive = true,
                updatedAt = isoAgo(125),
                sourceDevice = "Preview",
            ),
            FacultyLocation(
                facultyId = "preview-4",
                facultyName = "Prof. Arjun Kulkarni",
                department = "Cyber Law",
                building = "Law-block",
                floor = "3",
                room = "Computer Lab",
                confidence = 0.95,
                isLive = true,
                updatedAt = isoAgo(210),
                sourceDevice = "Preview",
            ),
            FacultyLocation(
                facultyId = "preview-5",
                facultyName = "Dr. Meera Iyer",
                department = "Arbitration & ADR",
                building = "Law-block",
                floor = "3",
                room = "Language Lab & Arbitration Centre",
                confidence = 0.91,
                isLive = true,
                updatedAt = isoAgo(340),
                sourceDevice = "Preview",
            ),
            FacultyLocation(
                facultyId = "preview-6",
                facultyName = "Prof. Rohan Sharma",
                department = "Criminal Law",
                building = "Law-block",
                floor = "1",
                room = "E-104",
                confidence = 0.87,
                isLive = true,
                updatedAt = isoAgo(495),
                sourceDevice = "Preview",
            ),
            FacultyLocation(
                facultyId = "preview-7",
                facultyName = "Dr. Neha Verma",
                department = "Academic Administration",
                building = "Law-block",
                floor = "0",
                room = "Administration & Examination Department (E-014)",
                confidence = 0.84,
                isLive = true,
                updatedAt = isoAgo(720),
                sourceDevice = "Preview",
            ),
            FacultyLocation(
                facultyId = "preview-8",
                facultyName = "Prof. Siddharth Joshi",
                department = "International Law",
                building = "Law-block",
                floor = "4",
                room = "Seminar Hall",
                confidence = 0.92,
                isLive = true,
                updatedAt = isoAgo(980),
                sourceDevice = "Preview",
            ),
            FacultyLocation(
                facultyId = "preview-9",
                facultyName = "Dr. Priya Deshmukh",
                department = "Environmental Law",
                building = "Law-block",
                floor = "4",
                room = "Tutorial room 1",
                confidence = 0.78,
                isLive = false,
                updatedAt = isoAgo(3900),
                sourceDevice = "Preview",
            ),
        )
    }
}
