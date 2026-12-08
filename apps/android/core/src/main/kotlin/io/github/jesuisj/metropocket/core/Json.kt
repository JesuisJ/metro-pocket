package io.github.jesuisj.metropocket.core

/**
 * Minimal JSON reader (RFC 8259) for the bundled shared files: fixtures, strings, tokens.
 * No dependency on purpose (pure JVM module, same code on the device and in unit tests).
 * Objects keep their key order. Integers become [Long], other numbers [Double], null becomes [JsonNull].
 */
object JsonNull {
    override fun toString() = "null"
}

class JsonException(message: String) : Exception(message)

object Json {
    fun parse(text: String): Any {
        val p = Parser(text)
        p.ws()
        val v = p.value()
        p.ws()
        if (p.i != text.length) throw JsonException("Trailing data at ${p.i}")
        return v
    }

    private class Parser(val s: String) {
        var i = 0

        fun ws() {
            while (i < s.length && s[i] in " \t\r\n") i++
        }

        fun value(): Any {
            if (i >= s.length) throw JsonException("Unexpected end")
            return when (val c = s[i]) {
                '{' -> obj()
                '[' -> arr()
                '"' -> str()
                't' -> lit("true", true)
                'f' -> lit("false", false)
                'n' -> lit("null", JsonNull)
                else -> if (c == '-' || c.isDigit()) num() else throw JsonException("Unexpected '$c' at $i")
            }
        }

        fun lit(word: String, v: Any): Any {
            if (!s.startsWith(word, i)) throw JsonException("Bad literal at $i")
            i += word.length
            return v
        }

        fun obj(): Map<String, Any> {
            val out = LinkedHashMap<String, Any>()
            i++
            ws()
            if (s.getOrNull(i) == '}') { i++; return out }
            while (true) {
                ws()
                if (s.getOrNull(i) != '"') throw JsonException("Expected key at $i")
                val k = str()
                ws()
                if (s.getOrNull(i) != ':') throw JsonException("Expected ':' at $i")
                i++
                ws()
                out[k] = value()
                ws()
                when (s.getOrNull(i)) {
                    ',' -> i++
                    '}' -> { i++; return out }
                    else -> throw JsonException("Expected ',' or '}' at $i")
                }
            }
        }

        fun arr(): List<Any> {
            val out = ArrayList<Any>()
            i++
            ws()
            if (s.getOrNull(i) == ']') { i++; return out }
            while (true) {
                ws()
                out.add(value())
                ws()
                when (s.getOrNull(i)) {
                    ',' -> i++
                    ']' -> { i++; return out }
                    else -> throw JsonException("Expected ',' or ']' at $i")
                }
            }
        }

        fun str(): String {
            val b = StringBuilder()
            i++
            while (true) {
                if (i >= s.length) throw JsonException("Unterminated string")
                val c = s[i++]
                when {
                    c == '"' -> return b.toString()
                    c == '\\' -> {
                        when (val e = s.getOrNull(i++) ?: throw JsonException("Bad escape")) {
                            '"', '\\', '/' -> b.append(e)
                            'b' -> b.append('\b')
                            'f' -> b.append('\u000C')
                            'n' -> b.append('\n')
                            'r' -> b.append('\r')
                            't' -> b.append('\t')
                            'u' -> {
                                if (i + 4 > s.length) throw JsonException("Bad \\u escape")
                                b.append(s.substring(i, i + 4).toInt(16).toChar())
                                i += 4
                            }
                            else -> throw JsonException("Bad escape \\$e")
                        }
                    }
                    c < ' ' -> throw JsonException("Control character in string at ${i - 1}")
                    else -> b.append(c)
                }
            }
        }

        fun num(): Any {
            val start = i
            if (s[i] == '-') i++
            while (i < s.length && s[i].isDigit()) i++
            var isInt = true
            if (i < s.length && s[i] == '.') { isInt = false; i++; while (i < s.length && s[i].isDigit()) i++ }
            if (i < s.length && (s[i] == 'e' || s[i] == 'E')) {
                isInt = false
                i++
                if (i < s.length && (s[i] == '+' || s[i] == '-')) i++
                while (i < s.length && s[i].isDigit()) i++
            }
            val t = s.substring(start, i)
            return if (isInt) t.toLong() else t.toDouble()
        }
    }
}

// Typed accessors used by the decoder (throw a readable error on a contract mismatch).
@Suppress("UNCHECKED_CAST")
internal fun Map<String, Any>.obj(k: String): Map<String, Any>? = (this[k] as? Map<String, Any>)
internal fun Map<String, Any>.str(k: String): String? = this[k] as? String
internal fun Map<String, Any>.int(k: String): Int? = (this[k] as? Long)?.toInt()
internal fun Map<String, Any>.bool(k: String): Boolean? = this[k] as? Boolean
@Suppress("UNCHECKED_CAST")
internal fun Map<String, Any>.list(k: String): List<Any>? = this[k] as? List<Any>
internal fun Map<String, Any>.req(k: String): String = str(k) ?: throw JsonException("missing \"$k\"")
