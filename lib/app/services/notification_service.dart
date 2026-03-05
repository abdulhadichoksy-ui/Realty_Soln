import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // If you're going to use other Firebase services in the background, such as Firestore,
  // make sure you call `Firebase.initializeApp()` before using other Firebase services.
  print('Handling a background message: ${message.messageId}');
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  /// Initialize notification service
  Future<void> initialize() async {
    print('NotificationService: Initializing...');
    if (_initialized) return;

    // Request permissions
    await requestPermissions();

    // Set up high priority channel for Android
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'high_importance_channel', // id
      'High Importance Notifications', // title
      description: 'This channel is used for important notifications.', // description
      importance: Importance.max,
    );

    // Create the channel
    await _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    // Initialize local notifications
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(settings);

    // Handle background messages
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // Handle foreground messages
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // Handle background messages (when app is in background but not terminated)
    FirebaseMessaging.onMessageOpenedApp.listen(_handleBackgroundMessage);

    // Save token if user is already logged in
    _saveTokenToFirestore();

    // Listen for auth changes to save token
    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        _saveTokenToFirestore();
      }
    });

    _initialized = true;
  }

  /// Request notification permissions
  Future<void> requestPermissions() async {
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      print('User granted notification permissions');
    } else {
      print('User declined notification permissions');
    }
  }

  /// Get FCM token for this device with error handling
  Future<String?> getToken() async {
    try {
      print('NotificationService: Fetching FCM token...');
      final token = await _messaging.getToken();
      if (token != null) {
        print('NotificationService: FCM token fetched successfully: $token');
      } else {
        print('NotificationService: FCM token is null (check Google Play Services)');
      }
      return token;
    } catch (e) {
      print('NotificationService: Error getting FCM token: $e');
      return null;
    }
  }

  /// Public method to manually trigger a token refresh and save
  Future<void> updateToken() async {
    print('NotificationService: updateToken() called manually');
    await _saveTokenToFirestore();
  }

  /// Test method to show a local notification immediately
  Future<void> showTestNotification() async {
    print('NotificationService: Showing test notification');
    await _showLocalNotification(
      title: 'Test Notification 🔔',
      body: 'If you see this, local notifications are working!',
      payload: '{"type": "test"}',
    );
  }

  /// Handle foreground messages
  void _handleForegroundMessage(RemoteMessage message) {
    print('Foreground message: ${message.notification?.title}');
    
    // Show local notification
    _showLocalNotification(
      title: message.notification?.title ?? 'New Notification',
      body: message.notification?.body ?? '',
      payload: message.data.toString(),
    );
  }

  /// Handle background messages (when app is in background but not terminated)
  void _handleBackgroundMessage(RemoteMessage message) {
    print('Background message opened: ${message.notification?.title}');
    // Handle navigation based on message data
  }

  /// Show local notification
  Future<void> _showLocalNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'high_importance_channel',
      'High Importance Notifications',
      channelDescription: 'This channel is used for important notifications.',
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
      enableVibration: true,
      playSound: true,
    );

    const iosDetails = DarwinNotificationDetails();

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      DateTime.now().millisecond,
      title,
      body,
      details,
      payload: payload,
    );
  }

  /// Send notification for rent due (called from background job or cloud function)
  Future<void> scheduleRentDueNotification({
    required String userId,
    required String propertyName,
    required DateTime dueDate,
  }) async {
    // In a real app, this would be handled by Cloud Functions
    // For now, we'll just create a local notification
    final daysUntilDue = dueDate.difference(DateTime.now()).inDays;
    
    if (daysUntilDue == 7) {
      await _showLocalNotification(
        title: 'Rent Due Soon',
        body: 'Your rent for $propertyName is due in 7 days',
      );
    }
  }

  /// Send notification when bid is received
  Future<void> notifyBidReceived({
    required String landlordId,
    required String ticketTitle,
    required String vendorName,
    required double amount,
  }) async {
    // Store notification in Firestore
    await FirebaseFirestore.instance.collection('notifications').add({
      'userId': landlordId,
      'type': 'bid_received',
      'title': 'New Bid Received',
      'body': '$vendorName placed a bid of AED ${amount.toStringAsFixed(0)} on "$ticketTitle"',
      'createdAt': FieldValue.serverTimestamp(),
      'read': false,
    });

    // Show local notification
    await _showLocalNotification(
      title: 'New Bid Received',
      body: '$vendorName placed a bid of AED ${amount.toStringAsFixed(0)} on "$ticketTitle"',
    );
  }

  /// Send notification when ticket is updated
  Future<void> notifyTicketUpdated({
    required String userId,
    required String ticketTitle,
    required String newStatus,
  }) async {
    // Store notification in Firestore
    await FirebaseFirestore.instance.collection('notifications').add({
      'userId': userId,
      'type': 'ticket_updated',
      'title': 'Ticket Updated',
      'body': '"$ticketTitle" status changed to $newStatus',
      'createdAt': FieldValue.serverTimestamp(),
      'read': false,
    });

    // Show local notification
    await _showLocalNotification(
      title: 'Ticket Updated',
      body: '"$ticketTitle" status changed to $newStatus',
    );
  }

  /// Send notification when payment is received
  Future<void> notifyPaymentReceived({
    required String vendorId,
    required double amount,
    required String ticketTitle,
  }) async {
    // Store notification in Firestore
    await FirebaseFirestore.instance.collection('notifications').add({
      'userId': vendorId,
      'type': 'payment_received',
      'title': 'Payment Received',
      'body': 'You received AED ${amount.toStringAsFixed(0)} for "$ticketTitle"',
      'createdAt': FieldValue.serverTimestamp(),
      'read': false,
    });

    // Show local notification
    await _showLocalNotification(
      title: 'Payment Received! 💰',
      body: 'You received AED ${amount.toStringAsFixed(0)} for "$ticketTitle"',
    );
  }

  /// Send notification when damages are identified during comparison
  Future<void> notifyDamagesIdentified({
    required String propertyId,
    required String propertyName,
    required String landlordId,
    required String? tenantId,
    required String damages,
  }) async {
    final title = 'Damages Identified: $propertyName';
    final body = 'AI has identified potential damages at $propertyName. Tap to view details.';

    // 1. Notify Landlord
    await _storeNotification(userId: landlordId, type: 'damages_identified', title: title, body: body);

    // 2. Notify Tenant (if linked)
    if (tenantId != null) {
      await _storeNotification(userId: tenantId, type: 'damages_identified', title: title, body: body);
    }

    // 3. Notify Admins
    await notifyAdmins(type: 'damages_identified', title: title, body: body);

    // Show local notification
    await _showLocalNotification(title: title, body: body);
  }

  /// Helper to notify all admin users
  Future<void> notifyAdmins({
    required String type,
    required String title,
    required String body,
  }) async {
    final adminSnapshot = await FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'admin')
        .get();

    for (var doc in adminSnapshot.docs) {
      await _storeNotification(userId: doc.id, type: type, title: title, body: body);
    }
  }

  /// Internal helper to store notification in Firestore
  Future<void> _storeNotification({
    required String userId,
    required String type,
    required String title,
    required String body,
  }) async {
    await FirebaseFirestore.instance.collection('notifications').add({
      'userId': userId,
      'type': type,
      'title': title,
      'body': body,
      'createdAt': FieldValue.serverTimestamp(),
      'read': false,
    });
  }

  /// Get unread notifications count
  Stream<int> getUnreadCount(String userId) {
    return FirebaseFirestore.instance
        .collection('notifications')
        .where('userId', isEqualTo: userId)
        .where('read', isEqualTo: false)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  /// Mark notification as read
  Future<void> markAsRead(String notificationId) async {
    await FirebaseFirestore.instance
        .collection('notifications')
        .doc(notificationId)
        .update({'read': true});
  }

  /// Internal helper to save FCM token to Firestore
  Future<void> _saveTokenToFirestore() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      print('NotificationService: No user logged in, skipping token save');
      return;
    }

    final token = await getToken();
    if (token == null) {
      print('NotificationService: FCM Token is NULL, cannot save');
      return;
    }
    
    print('NotificationService: Saving token to Firestore for user ${user.uid}');
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'fcmToken': token,
        'lastTokenUpdate': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      print('NotificationService: FCM Token successfully saved to Firestore');
    } catch (e) {
      print('NotificationService: Error saving token to Firestore: $e');
    }
  }
}
