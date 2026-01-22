package com.example.property_tax_app

import android.content.Intent
import android.os.Bundle
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    
    companion object {
        private const val TAG = "MainActivity"
        private const val CHANNEL = "com.example.property_tax_app/notifications"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        
        // Handle notification tap when app is launched from notification
        handleNotificationIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        
        // Handle notification tap when app is already running
        handleNotificationIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        // Set up method channel for communication with Flutter
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialNotification" -> {
                    val notificationData = getNotificationData(intent)
                    result.success(notificationData)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    private fun handleNotificationIntent(intent: Intent?) {
        if (intent != null) {
            val notificationData = getNotificationData(intent)
            if (notificationData != null) {
                Log.d(TAG, "Notification data: $notificationData")
                
                // You can handle the notification here or pass it to Flutter
                // For example, navigate to a specific screen based on notification type
                val notificationType = notificationData["type"]
                when (notificationType) {
                    "payment_success" -> {
                        // Navigate to payment success screen or receipt screen
                        Log.d(TAG, "Payment success notification received")
                    }
                    "payment_failed" -> {
                        // Navigate to payment screen to retry
                        Log.d(TAG, "Payment failed notification received")
                    }
                    "payment_reminder" -> {
                        // Navigate to payment screen
                        Log.d(TAG, "Payment reminder notification received")
                    }
                    "receipt" -> {
                        // Navigate to receipt screen
                        Log.d(TAG, "Receipt notification received")
                    }
                    else -> {
                        // Navigate to home screen or default screen
                        Log.d(TAG, "General notification received")
                    }
                }
            }
        }
    }

    private fun getNotificationData(intent: Intent): Map<String, String>? {
        val data = mutableMapOf<String, String>()
        
        // Get data from extras
        intent.extras?.let { extras ->
            for (key in extras.keySet()) {
                val value = extras.get(key)
                if (value != null) {
                    data[key] = value.toString()
                }
            }
        }
        
        // Check if this is a notification intent
        return if (data.isNotEmpty()) data else null
    }

    private fun navigateToScreen(screenName: String, data: Map<String, String>? = null) {
        // You can use Flutter's navigation to navigate to a specific screen
        // This would require setting up a method channel in Flutter to handle navigation
        Log.d(TAG, "Navigating to screen: $screenName with data: $data")
    }
}
