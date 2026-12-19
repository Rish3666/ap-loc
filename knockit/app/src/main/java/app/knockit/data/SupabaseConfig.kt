package app.knockit.data

/**
 * Public client-side Supabase configuration shared with the Campus Mapper app.
 *
 * Uses ONLY the public publishable key (`sb_publishable_...`), safe for client
 * distribution because Row Level Security allows `SELECT` only on
 * `public.faculty_locations` for anonymous clients.
 *
 * NEVER embed `service_role`, `sb_secret_...`, or database passwords here.
 */
object SupabaseConfig {
    const val URL = "https://mneisdmohpqxtxcajzgc.supabase.co"
    const val PUBLISHABLE_KEY = "sb_publishable_V0V79Wf7AgNPWc___7S-yQ_GClEfhQ2"
    const val TABLE_FACULTY_LOCATIONS = "faculty_locations"

    val restEndpoint: String
        get() = "$URL/rest/v1/$TABLE_FACULTY_LOCATIONS?select=*&order=updated_at.desc"

    val realtimeWebSocketUrl: String
        get() {
            val wsHost = URL
                .replaceFirst("https://", "wss://")
                .replaceFirst("http://", "ws://")
                .trimEnd('/')
            return "$wsHost/realtime/v1/websocket?apikey=$PUBLISHABLE_KEY&vsn=1.0.0"
        }
}
