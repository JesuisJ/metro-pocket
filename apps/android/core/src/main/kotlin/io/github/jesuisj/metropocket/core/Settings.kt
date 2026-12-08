package io.github.jesuisj.metropocket.core

enum class AppLanguage(val code: String) {
    FR("fr"), EN("en");

    companion object {
        fun of(code: String?): AppLanguage? = entries.firstOrNull { it.code == code }

        /** French unless the system prefers English (same rule as macOS / iOS). */
        fun systemDefault(preferred: List<String>): AppLanguage {
            for (tag in preferred) {
                if (tag.startsWith("fr")) return FR
                if (tag.startsWith("en")) return EN
            }
            return FR
        }
    }
}

data class UserSettings(
    val homeAddress: String = "",
    val useLocation: Boolean = true,
    val manualStation: String = "",
    val language: AppLanguage = AppLanguage.FR,
)

/** Storage behind [SettingsStore]: SharedPreferences on the device, a map in unit tests. */
interface KeyValueStore {
    fun getString(key: String): String?
    fun getBoolean(key: String): Boolean?
    /** Writes all values at once and returns only when they are on disk. */
    fun write(strings: Map<String, String>, booleans: Map<String, Boolean>)
    fun remove(keys: List<String>)
}

/** Local settings only. The home address never leaves the device and is never written to the repository. */
class SettingsStore(private val kv: KeyValueStore, private val defaultLanguage: AppLanguage) {
    object Key {
        const val HOME_ADDRESS = "settings.homeAddress"
        const val USE_LOCATION = "settings.useLocation"
        const val MANUAL_STATION = "settings.manualStation"
        const val LANGUAGE = "settings.language"
        val all = listOf(HOME_ADDRESS, USE_LOCATION, MANUAL_STATION, LANGUAGE)
    }

    fun load() = UserSettings(
        homeAddress = kv.getString(Key.HOME_ADDRESS) ?: "",
        useLocation = kv.getBoolean(Key.USE_LOCATION) ?: true,
        manualStation = kv.getString(Key.MANUAL_STATION) ?: "",
        language = AppLanguage.of(kv.getString(Key.LANGUAGE)) ?: defaultLanguage,
    )

    fun save(s: UserSettings) = kv.write(
        mapOf(
            Key.HOME_ADDRESS to s.homeAddress.trim(),
            Key.MANUAL_STATION to s.manualStation.trim(),
            Key.LANGUAGE to s.language.code,
        ),
        mapOf(Key.USE_LOCATION to s.useLocation),
    )

    fun saveLanguage(lang: AppLanguage) = kv.write(mapOf(Key.LANGUAGE to lang.code), emptyMap())

    /** Removes every saved setting (UI tests, `reset` launch extra). */
    fun reset() = kv.remove(Key.all)
}

/**
 * FR/EN strings from shared/translations/strings.json (same file for all 5 platforms).
 * In-app language switch, independent of the system language.
 */
class L10n(val language: AppLanguage, private val table: Map<String, String>) {
    /** Missing keys return the key itself (tests check that no key is missing). */
    fun t(key: String, vars: Map<String, String> = emptyMap()): String {
        var s = table[key] ?: key
        for ((k, v) in vars) s = s.replace("{$k}", v)
        return s
    }

    fun has(key: String) = table.containsKey(key)

    fun bubble(s: MochiState) = t("b_" + s.raw)
    fun catchLabel(c: CatchStatus) = when (c) {
        CatchStatus.CATCHABLE -> t("catchOk")
        CatchStatus.TIGHT -> t("catchTight")
        CatchStatus.TOO_LATE -> t("catchNo")
    }
    fun transfers(n: Int) = when (n) {
        0 -> t("transfers0")
        1 -> t("transfers1")
        else -> t("transfersN", mapOf("n" to n.toString()))
    }
    fun reason(r: UnknownReason) = t("r_" + r.raw)

    companion object {
        @Suppress("UNCHECKED_CAST")
        fun tables(stringsJson: String): Map<AppLanguage, Map<String, String>> {
            val root = Json.parse(stringsJson) as Map<String, Any>
            return AppLanguage.entries.associateWith { lang ->
                (root[lang.code] as? Map<String, Any> ?: emptyMap()).mapValues { it.value as String }
            }
        }
    }
}

/** Countdown block of the LCD (port of Swift `Countdown`). */
data class Countdown(val big: String, val unit: String, val label: String) {
    companion object {
        fun of(st: HomeStatus, l: L10n): Countdown {
            if (st.mochi == MochiState.UNKNOWN) return Countdown("--", "", l.t("unknownLbl"))
            if (st.mochi == MochiState.MISSED) return Countdown("--", "", l.t("missedLbl"))
            val r = st.remainingMinutes ?: return Countdown("--", "", l.t("unknownLbl"))
            return if (r < 0) Countdown("+${-r}", l.t("min"), l.t("lateBy")) else Countdown("$r", l.t("min"), l.t("leaveIn"))
        }

        /** Detail note under the LCD (DEADLINE_PASSED / MISSED / UNKNOWN). */
        fun detail(st: HomeStatus, l: L10n): String? = when (st.mochi) {
            MochiState.DEADLINE_PASSED -> st.routeStart?.let { l.t("d_DEADLINE_PASSED", mapOf("t" to ServiceTime.hm(it))) }
            MochiState.MISSED -> l.t("d_MISSED")
            MochiState.UNKNOWN -> st.reason?.let(l::reason) ?: l.t("d_UNKNOWN")
            else -> null
        }
    }
}
