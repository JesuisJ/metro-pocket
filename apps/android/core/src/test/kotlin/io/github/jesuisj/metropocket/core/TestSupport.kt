package io.github.jesuisj.metropocket.core

import java.io.File
import java.time.Instant

/** Repository root (passed by Gradle) — tests read shared/ directly, the single source of truth. */
object Repo {
    val root: File = File(System.getProperty("repoRoot") ?: error("repoRoot system property missing"))
    fun file(rel: String) = File(root, rel)
    fun text(rel: String) = file(rel).readText(Charsets.UTF_8)

    /** Same relative layout as the app assets generated from shared/ (see app/build.gradle.kts). */
    val reader = ResourceReader { path ->
        val rel = when {
            path.startsWith("fixtures/") -> "shared/test-fixtures/" + path.removePrefix("fixtures/")
            path == "translations/strings.json" -> "shared/translations/strings.json"
            path == "tokens/tokens.json" -> "shared/design-tokens/tokens.json"
            else -> error("unknown resource $path")
        }
        text(rel)
    }

    fun fixture(name: String) = MockTransitDataProvider.loadFixture(reader, name)
    val tables by lazy { L10n.tables(reader.read("translations/strings.json")) }
    fun l10n(lang: AppLanguage) = L10n(lang, tables.getValue(lang))
}

fun paris(iso: String): Instant = ServiceTime.parseIso(iso)!!

/**
 * Minimal JSON Schema (2020-12 subset) validator, same rules as the Swift test helper:
 * type, const, enum, required, properties, items, minItems, pattern, minimum, oneOf, $ref, format date-time.
 */
@Suppress("UNCHECKED_CAST")
class MiniSchema(private val root: Map<String, Any>) {
    fun validate(value: Any?, schema: Map<String, Any>, path: String = "$"): List<String> {
        (schema["\$ref"] as? String)?.let { ref ->
            val name = ref.removePrefix("#/\$defs/")
            val s = (root["\$defs"] as? Map<String, Any>)?.get(name) as? Map<String, Any> ?: return listOf("$path: bad ref $ref")
            return validate(value, s, path)
        }
        val errs = ArrayList<String>()
        (schema["oneOf"] as? List<Map<String, Any>>)?.let { one ->
            val ok = one.count { validate(value, it, path).isEmpty() }
            if (ok != 1) errs.add("$path: oneOf matched $ok")
            return errs
        }
        schema["const"]?.let { c -> if (c != value) errs.add("$path: const $c != $value") }
        (schema["enum"] as? List<String>)?.let { e -> if (value !is String || value !in e) errs.add("$path: $value not in enum") }
        schema["type"]?.let { t ->
            val types = (t as? List<String>) ?: listOf(t as String)
            if (types.none { matches(value, it) }) { errs.add("$path: expected $types"); return errs }
        }
        if (value is String) {
            if (schema["format"] == "date-time" && ServiceTime.parseIso(value) == null) errs.add("$path: bad date-time")
            (schema["pattern"] as? String)?.let { p -> if (!Regex(p).containsMatchIn(value)) errs.add("$path: pattern") }
        }
        val min = schema["minimum"]
        if (value is Number && min is Number && value.toDouble() < min.toDouble()) errs.add("$path: minimum")
        if (value is Map<*, *>) {
            val o = value as Map<String, Any>
            for (r in schema["required"] as? List<String> ?: emptyList()) if (!o.containsKey(r)) errs.add("$path: missing $r")
            val props = schema["properties"] as? Map<String, Any> ?: emptyMap()
            for ((k, v) in o) (props[k] as? Map<String, Any>)?.let { errs += validate(if (v === JsonNull) null else v, it, "$path.$k") }
        }
        if (value is List<*>) {
            (schema["minItems"] as? Long)?.let { if (value.size < it) errs.add("$path: minItems") }
            (schema["items"] as? Map<String, Any>)?.let { item ->
                value.forEachIndexed { i, v -> errs += validate(if (v === JsonNull) null else v, item, "$path[$i]") }
            }
        }
        return errs
    }

    private fun matches(v: Any?, type: String) = when (type) {
        "null" -> v == null
        "string" -> v is String
        "boolean" -> v is Boolean
        "integer" -> v is Long
        "number" -> v is Long || v is Double
        "object" -> v is Map<*, *>
        "array" -> v is List<*>
        else -> false
    }
}
