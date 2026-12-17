package net.posteo.jordihernandez.recetarios

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.provider.OpenableColumns
import androidx.annotation.RequiresApi
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.IOException

/**
 * Hosts the `recetarios/export` channel: saving exports (library, book, recipe)
 * where the user can see them, never in the app's private folders.
 *
 * - `createDocument(name)`: the system save dialog (Storage Access Framework),
 *   opening in Documents. Returns the document URI, or null if cancelled; error
 *   `no_dialog` if the device has no documents UI.
 * - `writeDocument(uri, source)`: copies [source] into the document; returns a
 *   label such as "Documents/biblioteca.recetarios".
 * - `deleteDocument(uri)`: removes a document after a failed export.
 * - `saveToDocuments(name, source)`: the no-dialog fallback, straight into the
 *   shared Documents folder (MediaStore on API 29+, the public folder with the
 *   storage permission on API 24-28); error `documents_unwritable` on failure.
 * - `openDocument()`: the system document picker for imports. Copies the picked
 *   document, a buffer at a time, into `cacheDir/import/` and returns that
 *   path, or null if cancelled. Unlike file_selector, it never holds the whole
 *   file in memory (a 150 MB library would exceed the app's heap).
 *
 * Also hosts the `recetarios/open` channel: files opened with the app from
 * other apps ("Open with", an `ACTION_VIEW` intent) are queued as URIs.
 * - native → Dart `pending`: something new is queued.
 * - `take()`: returns and clears the queued URIs.
 * - `copy(uri)`: copies one into `cacheDir/import/` like `openDocument` and
 *   returns the path.
 */
class MainActivity : FlutterActivity() {
    private var pendingOpen: MethodChannel.Result? = null
    private var pendingCreate: MethodChannel.Result? = null
    private var pendingSave: Triple<String, String, MethodChannel.Result>? = null
    private val openedUris = mutableListOf<String>()
    private var openChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler(::onCall)
        openChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, OPEN_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "take" -> {
                        result.success(ArrayList(openedUris))
                        openedUris.clear()
                    }
                    "copy" -> inBackground(result, ERROR_IO) {
                        copyToCache(Uri.parse(call.argument<String>("uri")!!))
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    // ------------------------------------------------------------ opened files

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Not on a recreation: that intent was handled already.
        if (savedInstanceState == null) queueOpened(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        queueOpened(intent)
    }

    private fun queueOpened(intent: Intent?) {
        val uri = intent?.data
        if (intent?.action != Intent.ACTION_VIEW || uri == null) return
        openedUris.add(uri.toString())
        openChannel?.invokeMethod("pending", null)
    }

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "createDocument" -> createDocument(call.argument<String>("name")!!, result)
            "writeDocument" -> inBackground(result, ERROR_IO) {
                writeDocument(Uri.parse(call.argument<String>("uri")!!), call.argument<String>("source")!!)
            }
            "deleteDocument" -> inBackground(result, ERROR_IO) {
                DocumentsContract.deleteDocument(contentResolver, Uri.parse(call.argument<String>("uri")!!))
                null
            }
            "saveToDocuments" ->
                saveToDocuments(call.argument<String>("name")!!, call.argument<String>("source")!!, result)
            "openDocument" -> openDocument(result)
            else -> result.notImplemented()
        }
    }

    // ------------------------------------------------------------ import picker

    private fun openDocument(result: MethodChannel.Result) {
        if (pendingOpen != null) {
            result.error(ERROR_BUSY, "A document picker is already open", null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            // .recetarios/.libro/.receta have no registered MIME type.
            type = "*/*"
        }
        try {
            pendingOpen = result
            startActivityForResult(intent, REQUEST_OPEN)
        } catch (e: ActivityNotFoundException) {
            pendingOpen = null
            result.error(ERROR_NO_DIALOG, e.message, null)
        }
    }

    /** Copies [uri] into an emptied `cacheDir/import/` and returns the copy's path. */
    private fun copyToCache(uri: Uri): String {
        val dir = File(cacheDir, "import")
        dir.deleteRecursively()
        if (!dir.mkdirs()) throw IOException("Cannot create $dir")
        var display: String? = null
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) display = c.getString(0)
        }
        val name = (display ?: "import").replace('/', '_')
        val target = File(dir, name)
        val input = contentResolver.openInputStream(uri) ?: throw IOException("Cannot open $uri")
        input.use { i -> target.outputStream().use { o -> i.copyTo(o, COPY_BUFFER) } }
        return target.path
    }

    // ---------------------------------------------------------------- save dialog

    private fun createDocument(name: String, result: MethodChannel.Result) {
        if (pendingCreate != null) {
            result.error(ERROR_BUSY, "A save dialog is already open", null)
            return
        }
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            // Generic binary keeps .recetarios/.libro/.receta as typed (a type
            // like application/zip would make the provider append ".zip").
            type = MIME_BINARY
            putExtra(Intent.EXTRA_TITLE, name)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                putExtra(
                    DocumentsContract.EXTRA_INITIAL_URI,
                    DocumentsContract.buildDocumentUri(EXTERNAL_STORAGE_AUTHORITY, "primary:Documents"),
                )
            }
        }
        try {
            pendingCreate = result
            startActivityForResult(intent, REQUEST_CREATE)
        } catch (e: ActivityNotFoundException) {
            pendingCreate = null
            result.error(ERROR_NO_DIALOG, e.message, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQUEST_OPEN) {
            val result = pendingOpen ?: return
            pendingOpen = null
            val uri = data?.data
            if (resultCode != RESULT_OK || uri == null) {
                result.success(null)
            } else {
                inBackground(result, ERROR_IO) { copyToCache(uri) }
            }
            return
        }
        if (requestCode == REQUEST_CREATE) {
            val result = pendingCreate
            pendingCreate = null
            result?.success(if (resultCode == RESULT_OK) data?.data?.toString() else null)
            return
        }
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun writeDocument(uri: Uri, source: String): String {
        val out = contentResolver.openOutputStream(uri, "wt") ?: throw IOException("Cannot open $uri")
        out.use { o -> FileInputStream(source).use { it.copyTo(o) } }
        return documentLabel(uri)
    }

    /** "Documents/<display name>" for primary-storage documents, else the display name. */
    private fun documentLabel(uri: Uri): String {
        var display: String? = null
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) display = c.getString(0)
        }
        val name = display ?: uri.lastPathSegment ?: ""
        val id = try {
            DocumentsContract.getDocumentId(uri)
        } catch (e: IllegalArgumentException) {
            null
        }
        if (id != null && id.startsWith("primary:")) {
            val folder = id.removePrefix("primary:").substringBeforeLast('/', "")
            if (folder.isNotEmpty()) return "$folder/$name"
        }
        return name
    }

    // ----------------------------------------------------- no-dialog fallback

    private fun saveToDocuments(name: String, source: String, result: MethodChannel.Result) {
        when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q ->
                inBackground(result, ERROR_UNWRITABLE) { saveWithMediaStore(name, source) }
            checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED ->
                inBackground(result, ERROR_UNWRITABLE) { saveToPublicFolder(name, source) }
            pendingSave != null -> result.error(ERROR_BUSY, "A save is already waiting for permission", null)
            else -> {
                pendingSave = Triple(name, source, result)
                requestPermissions(arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE), REQUEST_PERMISSION)
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode == REQUEST_PERMISSION) {
            val pending = pendingSave ?: return
            pendingSave = null
            val (name, source, result) = pending
            if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
                inBackground(result, ERROR_UNWRITABLE) { saveToPublicFolder(name, source) }
            } else {
                result.error(ERROR_UNWRITABLE, "Storage permission denied", null)
            }
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun saveWithMediaStore(name: String, source: String): String {
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(MediaStore.MediaColumns.MIME_TYPE, MIME_BINARY)
            put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOCUMENTS + "/")
        }
        val uri = contentResolver.insert(MediaStore.Files.getContentUri("external"), values)
            ?: throw IOException("MediaStore refused $name")
        try {
            val out = contentResolver.openOutputStream(uri, "wt") ?: throw IOException("Cannot open $uri")
            out.use { o -> FileInputStream(source).use { it.copyTo(o) } }
        } catch (e: Exception) {
            contentResolver.delete(uri, null, null)
            throw e
        }
        // MediaStore numbers a taken name itself ("name (1).ext"): report the real one.
        var saved = name
        contentResolver.query(uri, arrayOf(MediaStore.MediaColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) saved = c.getString(0)
        }
        return "${Environment.DIRECTORY_DOCUMENTS}/$saved"
    }

    private fun saveToPublicFolder(name: String, source: String): String {
        @Suppress("DEPRECATION")
        val dir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOCUMENTS)
        if (!dir.isDirectory && !dir.mkdirs()) throw IOException("Cannot create $dir")
        val target = freeName(dir, name)
        File(source).copyTo(target)
        return "${Environment.DIRECTORY_DOCUMENTS}/${target.name}"
    }

    /** [name] in [dir], or "base (n).ext" with the first free n. */
    private fun freeName(dir: File, name: String): File {
        val first = File(dir, name)
        if (!first.exists()) return first
        val dot = name.lastIndexOf('.')
        val base = if (dot > 0) name.substring(0, dot) else name
        val ext = if (dot > 0) name.substring(dot) else ""
        var n = 1
        while (true) {
            val candidate = File(dir, "$base ($n)$ext")
            if (!candidate.exists()) return candidate
            n++
        }
    }

    // ------------------------------------------------------------------ helpers

    private fun inBackground(result: MethodChannel.Result, errorCode: String, work: () -> Any?) {
        Thread {
            try {
                val value = work()
                runOnUiThread { result.success(value) }
            } catch (e: Exception) {
                runOnUiThread { result.error(errorCode, e.message, null) }
            }
        }.start()
    }

    companion object {
        private const val CHANNEL = "recetarios/export"
        private const val OPEN_CHANNEL = "recetarios/open"
        private const val REQUEST_CREATE = 0x7265
        private const val REQUEST_PERMISSION = 0x7266
        private const val REQUEST_OPEN = 0x7267
        private const val COPY_BUFFER = 64 * 1024
        private const val MIME_BINARY = "application/octet-stream"
        private const val EXTERNAL_STORAGE_AUTHORITY = "com.android.externalstorage.documents"
        private const val ERROR_NO_DIALOG = "no_dialog"
        private const val ERROR_UNWRITABLE = "documents_unwritable"
        private const val ERROR_BUSY = "busy"
        private const val ERROR_IO = "io_error"
    }
}
