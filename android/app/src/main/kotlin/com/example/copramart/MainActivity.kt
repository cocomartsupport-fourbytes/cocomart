package com.example.copramart

import android.content.ContentValues
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest
import java.security.SecureRandom
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

class MainActivity : FlutterActivity() {
    private lateinit var store: OfflineStore

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "copramart/preferences")
            .setMethodCallHandler { call, result ->
                val preferences = getSharedPreferences("cocomart_preferences", MODE_PRIVATE)
                when (call.method) {
                    "readTheme" -> result.success(preferences.getString("theme", null))
                    "saveTheme" -> {
                        val value = call.argument<String>("value")
                        if (value in listOf("light", "dark", "system")) {
                            preferences.edit().putString("theme", value).apply()
                            result.success(null)
                        } else result.error("INVALID_THEME", "Invalid theme choice.", null)
                    }
                    else -> result.notImplemented()
                }
            }
        store = OfflineStore()
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "copramart/offline_store")
            .setMethodCallHandler { call, result ->
                try {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<String, String>()
                    when (call.method) {
                        "get" -> result.success(store.get(args["bucket"] as String, args["key"] as String))
                        "all" -> result.success(store.all(args["bucket"] as String))
                        "put" -> {
                            store.put(args["bucket"] as String, args["key"] as String,
                                args["value"] as String)
                            result.success(null)
                        }
                        "delete" -> {
                            store.delete(args["bucket"] as String, args["key"] as String)
                            result.success(null)
                        }
                        "hashPassword" -> result.success(hashPassword(args["password"] as String))
                        "verifyPassword" -> result.success(verifyPassword(
                            args["password"] as String, args["stored"] as String))
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    result.error("OFFLINE_STORE", "Phone data could not be accessed.", null)
                }
            }
    }

    private fun derive(password: String, salt: ByteArray): ByteArray {
        val spec = PBEKeySpec(password.toCharArray(), salt, 210_000, 256)
        return try {
            SecretKeyFactory.getInstance("PBKDF2WithHmacSHA1").generateSecret(spec).encoded
        } finally {
            spec.clearPassword()
        }
    }

    private fun hashPassword(password: String): String {
        val salt = ByteArray(16).also { SecureRandom().nextBytes(it) }
        val hash = derive(password, salt)
        return Base64.encodeToString(salt, Base64.NO_WRAP) + ":" +
            Base64.encodeToString(hash, Base64.NO_WRAP)
    }

    private fun verifyPassword(password: String, stored: String): Boolean {
        val parts = stored.split(":")
        if (parts.size != 2) return false
        return try {
            val salt = Base64.decode(parts[0], Base64.DEFAULT)
            val expected = Base64.decode(parts[1], Base64.DEFAULT)
            MessageDigest.isEqual(expected, derive(password, salt))
        } catch (_: IllegalArgumentException) {
            false
        }
    }

    private inner class OfflineStore : SQLiteOpenHelper(this@MainActivity,
        "copramart_offline.db", null, 1) {
        override fun onCreate(db: SQLiteDatabase) {
            db.execSQL("CREATE TABLE records (bucket TEXT NOT NULL, key TEXT NOT NULL, " +
                "value TEXT NOT NULL, PRIMARY KEY (bucket, key))")
        }

        override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {}

        fun get(bucket: String, key: String): String? = readableDatabase.query("records",
            arrayOf("value"), "bucket=? AND key=?", arrayOf(bucket, key), null, null, null)
            .use { cursor -> if (cursor.moveToFirst()) cursor.getString(0) else null }

        fun all(bucket: String): List<String> = readableDatabase.query("records",
            arrayOf("value"), "bucket=?", arrayOf(bucket), null, null, null)
            .use { cursor ->
                val values = mutableListOf<String>()
                while (cursor.moveToNext()) values.add(cursor.getString(0))
                values
            }

        fun put(bucket: String, key: String, value: String) {
            val row = ContentValues().apply {
                put("bucket", bucket)
                put("key", key)
                put("value", value)
            }
            writableDatabase.insertWithOnConflict("records", null, row,
                SQLiteDatabase.CONFLICT_REPLACE)
        }

        fun delete(bucket: String, key: String) {
            writableDatabase.delete("records", "bucket=? AND key=?", arrayOf(bucket, key))
        }
    }
}
