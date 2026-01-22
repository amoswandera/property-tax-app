package com.example.property_tax_app.java

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

class MyFirebaseMessagingService : FirebaseMessagingService() {

    companion object {
        private const val TAG = "MyFirebaseMessagingService"
        private const val CHANNEL_ID = "high_importance_channel"
        private const val CHANNEL_NAME = "High Importance Notifications"
        private const val CHANNEL_DESCRIPTION = "This channel is used for important notifications."
    }

    override fun onNewToken(token: String) {
        super.onNewToken(token)
        Log.d(TAG, "Refreshed token: $token")
        
        // If you want to send messages to this application instance or
        // manage this apps subscriptions on the server side, send the
        // FCM registration token to your app server.
        sendRegistrationToServer(token)
    }

    override fun onMessageReceived(remoteMessage: RemoteMessage) {
        // There are two types of messages data messages and notification messages. Data messages are handled
        // here in onMessageReceived whether the app is in the foreground or background. Data messages are the type
        // traditionally used with GCM. Notification messages are only received here in onMessageReceived when the app
        // is in the foreground. When the app is in the background an automatically generated notification is displayed.
        // When the user taps on the notification they are returned to the app. Messages containing both notification
        // and data payloads are treated as notification messages. In this case the notification payload is delivered
        // to the system notification tray and the data payload is delivered to onMessageReceived.
        Log.d(TAG, "From: ${remoteMessage.from}")

        // Check if message contains a data payload.
        if (remoteMessage.data.isNotEmpty()) {
            Log.d(TAG, "Message data payload: ${remoteMessage.data}")
            
            // Handle different types of notifications based on data
            val notificationType = remoteMessage.data["type"] ?: "general"
            when (notificationType) {
                "payment_success" -> handlePaymentSuccessNotification(remoteMessage)
                "payment_failed" -> handlePaymentFailedNotification(remoteMessage)
                "payment_reminder" -> handlePaymentReminderNotification(remoteMessage)
                "receipt" -> handleReceiptNotification(remoteMessage)
                else -> handleGeneralNotification(remoteMessage)
            }
        }

        // Check if message contains a notification payload.
        remoteMessage.notification?.let {
            Log.d(TAG, "Message Notification Body: ${it.body}")
            // Show notification if app is in foreground
            sendNotification(it.title, it.body, remoteMessage.data)
        }
    }

    private fun handlePaymentSuccessNotification(remoteMessage: RemoteMessage) {
        val title = remoteMessage.notification?.title ?: "Payment Successful"
        val body = remoteMessage.notification?.body ?: "Your payment has been processed successfully"
        sendNotification(title, body, remoteMessage.data)
    }

    private fun handlePaymentFailedNotification(remoteMessage: RemoteMessage) {
        val title = remoteMessage.notification?.title ?: "Payment Failed"
        val body = remoteMessage.notification?.body ?: "Your payment could not be processed"
        sendNotification(title, body, remoteMessage.data)
    }

    private fun handlePaymentReminderNotification(remoteMessage: RemoteMessage) {
        val title = remoteMessage.notification?.title ?: "Payment Reminder"
        val body = remoteMessage.notification?.body ?: "You have a payment due soon"
        sendNotification(title, body, remoteMessage.data)
    }

    private fun handleReceiptNotification(remoteMessage: RemoteMessage) {
        val title = remoteMessage.notification?.title ?: "Receipt Available"
        val body = remoteMessage.notification?.body ?: "Your payment receipt is ready"
        sendNotification(title, body, remoteMessage.data)
    }

    private fun handleGeneralNotification(remoteMessage: RemoteMessage) {
        val title = remoteMessage.notification?.title ?: "Property Tax App"
        val body = remoteMessage.notification?.body ?: "You have a new notification"
        sendNotification(title, body, remoteMessage.data)
    }

    private fun sendNotification(title: String?, messageBody: String?, data: Map<String, String>) {
        val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        
        // Create notification channel for Android O and above
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                CHANNEL_NAME,
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = CHANNEL_DESCRIPTION
                enableLights(true)
                enableVibration(true)
            }
            notificationManager.createNotificationChannel(channel)
        }

        // Create notification
        val notificationBuilder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_dialog_info) // Replace with your app icon
            .setContentTitle(title)
            .setContentText(messageBody)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setDefaults(NotificationCompat.DEFAULT_ALL)
            .setContentIntent(createPendingIntent(data))

        // Show notification
        notificationManager.notify(System.currentTimeMillis().toInt(), notificationBuilder.build())
    }

    private fun createPendingIntent(data: Map<String, String>)? {
        // TODO: Create a pending intent to handle notification tap
        // This should open your Flutter app with the appropriate screen based on the notification data
        return null
    }

    private fun sendRegistrationToServer(token: String) {
        // TODO: Implement this to send token to your server
        // You can use HTTP request or any other method to send the token to your backend
        Log.d(TAG, "Sending registration token to server: $token")
    }

    override fun onDeletedMessages() {
        super.onDeletedMessages()
        Log.d(TAG, "Deleted messages on server")
    }

    override fun onMessageSent(messageId: String) {
        super.onMessageSent(messageId)
        Log.d(TAG, "Message sent: $messageId")
    }

    override fun onSendError(messageId: String, exception: Exception) {
        super.onSendError(messageId, exception)
        Log.e(TAG, "Send error for message: $messageId", exception)
    }
}
