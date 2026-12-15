package com.cardnest.cardnest

import java.io.File
import java.io.IOException
import java.io.RandomAccessFile
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.Callable
import java.util.concurrent.ExecutorCompletionService
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/** All mirrors in one request must refer to the same signed APK. */
internal class ApkDownloader(private val progress: (Long, Long) -> Unit) {
    private data class Mirror(val url: String, val size: Long, val ranges: Boolean)
    private var received = 0L
    private var lastProgress = 0L

    @Synchronized
    private fun advance(bytes: Int, size: Long) {
        received += bytes
        val now = System.nanoTime()
        if (now - lastProgress >= 120_000_000L || received == size) {
            progress(received, size)
            lastProgress = now
        }
    }

    private fun <T> request(
        url: String, head: Boolean = false, range: String? = null,
        block: (HttpURLConnection) -> T
    ): T {
        var current = URL(url)
        repeat(6) {
            val conn = current.openConnection() as HttpURLConnection
            try {
                conn.instanceFollowRedirects = false
                conn.connectTimeout = if (head) 1800 else 8000
                conn.readTimeout = if (head) 1800 else 15000
                conn.requestMethod = if (head) "HEAD" else "GET"
                conn.setRequestProperty("Accept-Encoding", "identity")
                conn.setRequestProperty("User-Agent", "Subly-Android/1.3.1")
                if (range != null) conn.setRequestProperty("Range", "bytes=$range")
                if (conn.responseCode !in 300..399) return block(conn)
                val next = URL(current, conn.getHeaderField("Location") ?: throw IOException("Missing Location"))
                if (current.protocol == "https" && next.protocol != "https") throw IOException("Unsafe redirect")
                current = next
            } finally {
                conn.disconnect()
            }
        }
        throw IOException("Too many redirects")
    }

    private fun probe(url: String): Mirror? = runCatching {
        request(url, head = true) { conn ->
            if (conn.responseCode !in 200..299) return@request null
            Mirror(url, conn.contentLengthLong, conn.getHeaderField("Accept-Ranges").equals("bytes", true))
        }
    }.getOrNull()

    fun download(urls: List<String>, target: File, expected: String, size: Long): Boolean {
        if (!expected.matches(Regex("[a-fA-F0-9]{64}"))) return false
        val part = File(target.parentFile, target.name + ".part")
        val pool = Executors.newFixedThreadPool(4)
        val probes = ExecutorCompletionService<Mirror?>(pool)
        val remaining = urls.toMutableSet()
        remaining.forEach { url -> probes.submit(Callable { probe(url) }) }
        var pending = remaining.size
        var failure: Exception? = null
        var mismatch = false
        try {
            val deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(2)
            while (remaining.isNotEmpty()) {
                var winner: Mirror? = null
                while (winner == null && pending > 0) {
                    val task = probes.poll((deadline - System.nanoTime()).coerceAtLeast(0), TimeUnit.NANOSECONDS)
                        ?: break
                    pending--
                    val result = task.get()
                    if (result != null && result.url in remaining) winner = result
                }
                // HEAD may be blocked even when GET works.
                val mirror = winner ?: Mirror(remaining.first(), size, false)
                remaining.remove(mirror.url)
                val total = if (size > 0) size else mirror.size
                try {
                    if (mirror.ranges && total > 2L * 1024 * 1024) {
                        try {
                            parallel(mirror.url, part, total)
                        } catch (_: Exception) {
                            // invokeAll has joined all writers. Sparse chunks cannot be resumed.
                            RandomAccessFile(part, "rw").use { it.setLength(0) }
                            stream(mirror.url, part, total)
                        }
                    } else {
                        stream(mirror.url, part, total)
                    }
                    if (!digest(part).equals(expected, true)) {
                        mismatch = true
                        part.delete()
                        continue
                    }
                    if (!part.renameTo(target)) throw IOException("Cannot publish verified APK")
                    progress(target.length(), target.length())
                    return true
                } catch (e: Exception) {
                    failure = e
                    part.delete()
                }
            }
            if (mismatch) return false
            throw failure ?: IOException("No APK mirrors")
        } finally {
            pool.shutdownNow()
            part.delete()
        }
    }

    private fun parallel(url: String, part: File, total: Long) {
        received = 0
        RandomAccessFile(part, "rw").use { it.setLength(total) }
        val pool = Executors.newFixedThreadPool(4)
        try {
            pool.invokeAll((0..3).map { index ->
                Callable {
                    val start = total * index / 4
                    val end = total * (index + 1) / 4 - 1
                    request(url, range = "$start-$end") { conn ->
                        checkRange(conn, start, end, total)
                        write(conn, part, start, end - start + 1, total)
                    }
                }
            }).forEach { it.get() }
        } finally {
            pool.shutdownNow()
        }
    }

    private fun checkRange(conn: HttpURLConnection, start: Long, end: Long, total: Long) {
        if (conn.responseCode != 206 ||
            !conn.getHeaderField("Content-Range").equals("bytes $start-$end/$total", true)) {
            throw IOException("Invalid range response")
        }
    }

    private fun stream(url: String, part: File, size: Long) {
        var total = size
        repeat(2) { attempt ->
            val start = part.length().takeIf { it > 0 && it < total } ?: 0L
            try {
                request(url, range = if (start > 0) "$start-" else null) { conn ->
                    val offset = when {
                        conn.responseCode == 200 -> {
                            RandomAccessFile(part, "rw").use { it.setLength(0) }
                            if (total <= 0) total = conn.contentLengthLong
                            0L
                        }
                        start > 0 -> {
                            checkRange(conn, start, total - 1, total)
                            start
                        }
                        else -> throw IOException("HTTP ${conn.responseCode}")
                    }
                    received = offset
                    write(conn, part, offset, total - offset, total)
                }
                return
            } catch (e: IOException) {
                if (attempt > 0 || part.length() == 0L) throw e
                if (start > 0) part.delete()
            }
        }
    }

    private fun write(conn: HttpURLConnection, file: File, offset: Long, length: Long, total: Long) {
        conn.inputStream.use { input ->
            RandomAccessFile(file, "rw").use { out ->
                out.seek(offset)
                val buffer = ByteArray(64 * 1024)
                var written = 0L
                while (true) {
                    val count = input.read(buffer)
                    if (count < 0) break
                    written += count
                    if (length > 0 && written > length) throw IOException("Oversized response")
                    out.write(buffer, 0, count)
                    advance(count, total)
                }
                if (length > 0 && written != length) throw IOException("Incomplete response")
            }
        }
    }

    private fun digest(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val n = input.read(buffer)
                if (n < 0) break
                digest.update(buffer, 0, n)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }
}
