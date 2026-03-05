const functions = require("firebase-functions");
const { firestore } = require("firebase-functions/v1");
const admin = require("firebase-admin");
require('dotenv').config();

admin.initializeApp();
const messaging = admin.messaging();
const db = admin.firestore();
const stripe = require("stripe")(process.env.STRIPE_SECRET_KEY);

/**
 * Helper to send a push notification to a specific user.
 */
async function sendPushNotification(userId, title, body, data = {}) {
  try {
    const userDoc = await db.collection("users").doc(userId).get();
    if (!userDoc.exists) return;

    const fcmToken = userDoc.data().fcmToken;
    if (!fcmToken) {
      console.log(`No FCM token for user ${userId}`);
      return;
    }

    const message = {
      notification: {
        title: title,
        body: body,
      },
      data: {
        ...data,
        click_action: "FLUTTER_NOTIFICATION_CLICK",
      },
      token: fcmToken,
      android: {
        priority: "high",
        notification: {
          channelId: "high_importance_channel",
        },
      },
      apns: {
        payload: {
          aps: {
            contentAvailable: true,
            sound: "default",
          },
        },
      },
    };

    const response = await messaging.send(message);

    // Also try to send email if user has one
    const userEmail = userDoc.data().email;
    if (userEmail) {
      await sendEmailNotification(userEmail, title, body);
    }

    return response;
  } catch (error) {
    console.error(`Error sending push notification to ${userId}:`, error);

    // Log failures to a diagnostic collection in Firestore
    await db.collection("notification_errors").add({
      userId,
      error: error.message,
      title,
      timestamp: admin.firestore.FieldValue.serverTimestamp(),
      status: 'failure'
    });
  }
}


/**
 * Helper to send Email Notification
 */
const nodemailer = require('nodemailer');

async function sendEmailNotification(to, subject, text) {
  // fast fail if config is missing
  const emailUser = process.env.EMAIL_USER;
  const emailPass = process.env.EMAIL_PASS;

  if (!emailUser || !emailPass) {
    console.error("EMAIL ERROR: Missing EMAIL_USER or EMAIL_PASS in environment variables");
    console.error("EMAIL_USER:", emailUser ? "SET" : "NOT SET");
    console.error("EMAIL_PASS:", emailPass ? "SET" : "NOT SET");
    return;
  }

  console.log(`EMAIL DEBUG: Attempting to send to ${to} from ${emailUser}`);

  // Create transporter at runtime to ensure config is available
  const transporter = nodemailer.createTransport({
    service: 'gmail',
    auth: {
      user: emailUser,
      pass: emailPass
    }
  });

  try {
    const info = await transporter.sendMail({
      from: `"RealtySoln App" <${emailUser}>`,
      to: to,
      subject: subject,
      text: text,
      html: `<div style="font-family: Arial, sans-serif; padding: 20px;">
              <h2>${subject}</h2>
              <p>${text}</p>
              <hr>
              <p style="font-size: 12px; color: #888;">This is an automated notification from your Realty App.</p>
             </div>`
    });
    console.log("EMAIL SUCCESS: Message sent: %s", info.messageId);
  } catch (error) {
    console.error("EMAIL FAILURE: Error sending email:", error);
  }
}

/**
 * Helper to log activity centrally.
 */
async function logActivity(action, details, category, performedBy, relatedEntityId = null) {
  try {
    const log = {
      action,
      details,
      category,
      performedBy,
      timestamp: admin.firestore.FieldValue.serverTimestamp(),
      source: 'cloud_functions',
    };
    if (relatedEntityId) log.relatedEntityId = relatedEntityId;
    await db.collection('activity_logs').add(log);
  } catch (err) {
    console.error('logActivity failed:', err);
  }
}

/**
 * Helper to authenticate user from context or manual idToken.
 */
async function authenticateUser(data, context) {
  const payload = data.data || data;

  // 1. Try context.auth (Standard)
  if (context.auth) {
    return {
      uid: context.auth.uid,
      token: context.auth.token,
    };
  }

  // 2. Fallback to manual idToken
  if (payload.idToken) {
    try {
      const decodedToken = await admin.auth().verifyIdToken(payload.idToken);
      return {
        uid: decodedToken.uid,
        token: decodedToken,
      };
    } catch (error) {
      console.error("Token verification failed:", error);
      throw new functions.https.HttpsError(
        "unauthenticated",
        "Invalid authentication token."
      );
    }
  }

  throw new functions.https.HttpsError(
    "unauthenticated",
    "Authentication is required."
  );
}

/**
 * Creates a new user in Firebase Auth, sets their custom role claim, and
 * creates a corresponding user document in Firestore.
 */
exports.createUser = functions.https.onCall(async (data, context) => {
  const payload = data.data || data;

  // 1. Authenticate the caller
  const caller = await authenticateUser(data, context);

  // 2. Verify Admin role (Case-insensitive)
  const callerRole = caller.token.role || "";
  if (callerRole.toLowerCase() !== "admin") {
    // Fallback: Check Firestore directly
    const callerDoc = await admin.firestore().collection("users").doc(caller.uid).get();
    const dbRole = callerDoc.exists ? (callerDoc.data().role || "") : "";
    if (dbRole.toLowerCase() !== "admin") {
      throw new functions.https.HttpsError(
        "permission-denied",
        "You must be an admin to create users."
      );
    }
  }

  const {
    email,
    password,
    fullName,
    phoneNumber, // Added phoneNumber
    role,
    landlordEmail,
    propertyId,
    vendorType,
    specialization,
    tradeLicenseUrl,
    bankDocumentsUrl,
  } = payload;

  if (!email || !password || !fullName || !role) {
    throw new functions.https.HttpsError(
      "invalid-argument",
      "Missing required user data (email, password, fullName, role)."
    );
  }

  try {
    let landlordId = null;

    if (role === "Tenant" && landlordEmail) {
      const landlordQuery = await admin
        .firestore()
        .collection("users")
        .where("email", "==", landlordEmail)
        .limit(1)
        .get();
      if (landlordQuery.empty) {
        throw new functions.https.HttpsError(
          "not-found",
          `No landlord found with the email: ${landlordEmail}`
        );
      }
      const landlordDoc = landlordQuery.docs[0];
      const landlordData = landlordDoc.data();
      if (landlordData.role !== "Landlord") {
        throw new functions.https.HttpsError(
          "failed-precondition",
          `The user with email ${landlordEmail} is not a landlord.`
        );
      }
      landlordId = landlordDoc.id;
    }

    const userRecord = await admin.auth().createUser({
      email,
      password,
      displayName: fullName,
      phoneNumber: phoneNumber || undefined, // Optional in Auth
    });

    await admin.auth().setCustomUserClaims(userRecord.uid, { role });

    const userDocData = {
      uid: userRecord.uid,
      email,
      fullName,
      role,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      isApproved: false,
    };

    // Only add phoneNumber if it was provided (field is optional)
    if (phoneNumber) userDocData.phoneNumber = phoneNumber;

    if (role === "Tenant") {
      if (landlordId) userDocData.landlordId = landlordId;
      if (propertyId) userDocData.propertyId = propertyId;
    }

    const normalizedRole = role ? role.toLowerCase() : "";

    if (normalizedRole === "vendor") {
      if (vendorType) {
        userDocData.vendorType = vendorType;
        // Start with type tag
        userDocData.tags = vendorType === "In-house" ? ["inhouse"] : ["third-party"];
      }

      // Handle specializations (can be single string or array)
      if (specialization) {
        userDocData.specialization = specialization;
        const specTags = Array.isArray(specialization) ? specialization : [specialization];
        if (!userDocData.tags) userDocData.tags = [];
        specTags.forEach(tag => {
          if (!userDocData.tags.includes(tag)) userDocData.tags.push(tag);
        });
      }

      if (vendorType === "Third-party") {
        if (tradeLicenseUrl) userDocData.tradeLicenseUrl = tradeLicenseUrl;
        if (bankDocumentsUrl) userDocData.bankDocumentsUrl = bankDocumentsUrl;
      }
    }

    await admin.firestore().collection("users").doc(userRecord.uid).set(userDocData);

    // 4. Log Activity centrally
    await logActivity(
      'User Created',
      `Admin created new ${role} account for ${fullName} (${email}).`,
      'User',
      caller.uid,
      userRecord.uid
    );

    return {
      status: "success",
      message: `User ${fullName} created successfully.`,
      uid: userRecord.uid,
    };
  } catch (error) {
    console.error("Error creating user:", error);
    if (error instanceof functions.https.HttpsError) throw error;
    throw new functions.https.HttpsError("internal", error.message);
  }
});

/**
 * Deletes a user from Firebase Auth and Firestore.
 */
exports.deleteUser = functions.https.onCall(async (data, context) => {
  const payload = data.data || data;

  // 1. Authenticate the caller
  const caller = await authenticateUser(data, context);

  // 2. Verify Admin role (Case-insensitive)
  const callerRole = caller.token.role || "";
  if (callerRole.toLowerCase() !== "admin") {
    const callerDoc = await admin.firestore().collection("users").doc(caller.uid).get();
    const dbRole = callerDoc.exists ? (callerDoc.data().role || "") : "";
    if (dbRole.toLowerCase() !== "admin") {
      throw new functions.https.HttpsError("permission-denied", "Admin only.");
    }
  }

  const { uid } = payload;
  if (!uid) {
    throw new functions.https.HttpsError("invalid-argument", "Target UID required.");
  }

  try {
    await admin.auth().deleteUser(uid);
    await admin.firestore().collection("users").doc(uid).delete();
    return { status: "success", message: "User deleted successfully." };
  } catch (error) {
    console.error("Error deleting user:", error);
    throw new functions.https.HttpsError("internal", error.message);
  }
});

/**
 * Creates a Stripe Payment Intent.
 * Returns the clientSecret to the frontend.
 */
exports.createPaymentIntent = functions.https.onCall(async (data, context) => {
  const payload = data.data || data;

  // 1. Authenticate user
  const caller = await authenticateUser(data, context);

  const { amount, currency = "aed" } = payload;

  if (!amount || isNaN(amount)) {
    throw new functions.https.HttpsError(
      "invalid-argument",
      "Valid amount is required."
    );
  }

  try {
    // 2. Create Payment Intent with Stripe
    const paymentIntent = await stripe.paymentIntents.create({
      amount: Math.round(amount), // Stripe expects amount in smallest currency unit (cents/fils)
      currency: currency.toLowerCase(),
      // Optional: Add metadata for tracking
      metadata: {
        userId: caller.uid,
        userEmail: caller.token.email || "",
      },
      // For Google Pay/Apple Pay, we can specify automatic payment methods
      automatic_payment_methods: {
        enabled: true,
      },
    });

    // 3. Return the client secret
    return {
      clientSecret: paymentIntent.client_secret,
      id: paymentIntent.id,
    };
  } catch (error) {
    console.error("Stripe Error:", error);
    throw new functions.https.HttpsError(
      "internal",
      error.message || "Failed to create payment intent."
    );
  }
});

/**
 * Callable function for admins to send broadcast notifications.
 */
exports.sendBroadcastNotification = functions.https.onCall(async (data, context) => {
  const payload = data.data || data;
  const caller = await authenticateUser(data, context);

  // Verify Admin (Case-insensitive)
  const callerDoc = await admin.firestore().collection("users").doc(caller.uid).get();
  const dbRole = callerDoc.exists ? (callerDoc.data().role || "") : "";
  if (dbRole.toLowerCase() !== "admin") {
    throw new functions.https.HttpsError("permission-denied", "Admin only.");
  }

  const { title, message, audience, broadcastId } = payload;
  if (!title || !message) {
    throw new functions.https.HttpsError("invalid-argument", "Title and message are required.");
  }

  try {
    let usersQuery = admin.firestore().collection("users");
    if (audience && audience !== "all") {
      usersQuery = usersQuery.where("role", "==", audience); // Corrected 'isEqualTo' to '=='
    }

    const usersSnapshot = await usersQuery.get();
    const tokens = [];
    const userIds = [];

    usersSnapshot.forEach((doc) => {
      const userData = doc.data();
      if (userData.fcmToken) {
        tokens.push(userData.fcmToken);
        userIds.push(doc.id);
      }
    });

    if (tokens.length === 0) {
      return { recipientCount: 0 };
    }

    // Send multicast message
    const multicastMessage = {
      notification: {
        title: title,
        body: message,
      },
      data: {
        type: "broadcast",
        broadcastId: broadcastId || "",
      },
      tokens: tokens,
      android: {
        priority: "high",
        notification: {
          channelId: "high_importance_channel",
        },
      },
      apns: {
        payload: {
          aps: {
            sound: "default",
          },
        },
      },
    };

    const response = await admin.messaging().sendEachForMulticast(multicastMessage);

    // Create individual notification records in Firestore for each user
    const batch = admin.firestore().batch();
    userIds.forEach((uid) => {
      const notifRef = admin.firestore().collection("users").doc(uid).collection("notifications").doc();
      batch.set(notifRef, {
        title: title,
        message: message,
        type: "broadcast",
        isRead: false,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        broadcastId: broadcastId || "",
      });
    });
    await batch.commit();

    return {
      recipientCount: response.successCount,
    };
  } catch (error) {
    console.error("Error sending broadcast:", error);
    throw new functions.https.HttpsError("internal", error.message);
  }
});

/**
 * Trigger: Notify when a new activity log is created.
 * This ensures that "almost everything" triggers a notification as requested.
 */
exports.onActivityCreated = firestore
  .document("activity_logs/{logId}")
  .onCreate(async (snapshot, context) => {
    const data = snapshot.data();
    const { action, details, performedBy, relatedEntityId, category } = data;

    // Use details as the body, action as the title
    const title = action;
    const body = details;

    // Identify who needs to be notified based on the category and relatedEntityId
    // 1. If it's a ticket related activity, notify the involved users
    if (category === "Maintenance" && relatedEntityId) {
      const ticketDoc = await admin.firestore().collection("maintenance_tickets").doc(relatedEntityId).get();
      if (ticketDoc.exists) {
        const ticket = ticketDoc.data();
        const involvedUsers = [ticket.tenantId, ticket.landlordId, ticket.assignedVendorId].filter(id => id && id !== performedBy);

        for (const userId of [...new Set(involvedUsers)]) {
          await sendPushNotification(userId, title, body, {
            type: "activity",
            logId: context.params.logId,
            ticketId: relatedEntityId
          });
        }
      }
    }

    // 2. Always notify admins of important categories
    if (["User", "Rent", "Maintenance"].includes(category)) {
      const admins = await admin.firestore().collection("users").where("role", "in", ["Admin", "admin"]).get();
      for (const adminDoc of admins.docs) {
        if (adminDoc.id !== performedBy) {
          await sendPushNotification(adminDoc.id, `Alert: ${title}`, body, {
            type: "activity_alert",
            category: category
          });
        }
      }
    }
  });

/**
 * Trigger: Notify newly created users via Email.
 * Since they don't have an FCM token yet, email is the only way to reach them.
 */
exports.onUserCreated = firestore
  .document("users/{userId}")
  .onCreate(async (snapshot, context) => {
    const userData = snapshot.data();
    const { email, fullName, role } = userData;

    if (!email) {
      console.log(`No email for new user ${context.params.userId}, skipping welcome email.`);
      return;
    }

    const subject = `Welcome to RealtySoln, ${fullName}!`;
    const body = `Your ${role} account has been successfully created. \n\nPlease download the app and log in with your credentials to get started.`;

    try {
      await sendEmailNotification(email, subject, body);
      console.log(`Welcome email sent to ${email}`);

      // Also add a persistent in-app notification
      await db.collection("users").doc(context.params.userId).collection("notifications").add({
        title: subject,
        message: body,
        type: "welcome",
        isRead: false,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      console.log(`In-app welcome notification added for ${context.params.userId}`);

    } catch (error) {
      console.error(`Failed to send welcome email to ${email}:`, error);
    }
  });

/**
 * Trigger: Notify landlord and admins when a new maintenance ticket is created.
 */
exports.onTicketCreated = firestore
  .document("maintenance_tickets/{ticketId}")
  .onCreate(async (snapshot, context) => {
    const ticket = snapshot.data();
    const title = "New Maintenance Request";
    const body = `"${ticket.title}" has been reported at property.`;
    const data = { type: "ticket_created", ticketId: context.params.ticketId };

    // 1. Notify Landlord
    if (ticket.landlordId) {
      await sendPushNotification(ticket.landlordId, title, body, data);
    }

    // 2. Notify Admins
    const admins = await admin.firestore().collection("users").where("role", "in", ["Admin", "admin"]).get();
    for (const adminDoc of admins.docs) {
      await sendPushNotification(adminDoc.id, `Admin Alert: ${title}`, body, data);
    }

    // 3. Notify Relevant Vendors (New Opportunity)
    // Notify vendors who have a matching tag (e.g., 'Plumber')
    let vendorTag = ticket.vendorTag || ticket.category || 'General';

    // Normalize tags for robust matching
    const tagMap = {
      'Plumbing': 'Plumber',
      'Electrical': 'Electrician',
      'AC': 'HVAC Technician',
      'Air Conditioning': 'HVAC Technician',
      'HVAC': 'HVAC Technician',
      'Painting': 'Painter',
      'Cleaning': 'Cleaner',
      'Security': 'Security Specialist'
    };

    if (tagMap[vendorTag]) {
      vendorTag = tagMap[vendorTag];
    }

    if (vendorTag) {
      try {
        const vendorsSnapshot = await admin.firestore().collection("users")
          .where("role", "==", "Vendor")
          .where("tags", "array-contains", vendorTag)
          .get();

        for (const vendorDoc of vendorsSnapshot.docs) {
          await sendPushNotification(
            vendorDoc.id,
            "New Job Opportunity! 🛠️",
            `A new ${vendorTag} ticket is available for bidding: "${ticket.title}"`,
            { type: "new_opportunity", ticketId: context.params.ticketId }
          );
        }
      } catch (e) {
        console.error("Error notifying vendors:", e);
      }
    }
  });

/**
 * Trigger: Notify when a new bid is placed.
 * Path: maintenance_tickets/{ticketId}/bids/{bidId}
 */
exports.onBidCreated = firestore
  .document("maintenance_tickets/{ticketId}/bids/{bidId}")
  .onCreate(async (snapshot, context) => {
    const bid = snapshot.data();
    const ticketDoc = await admin.firestore().collection("maintenance_tickets").doc(context.params.ticketId).get();

    if (ticketDoc.exists) {
      const ticket = ticketDoc.data();
      // Notify Landlord
      await sendPushNotification(
        ticket.landlordId,
        "New Bid Received",
        `A new bid of AED ${bid.amount} has been placed on "${ticket.title}"`,
        { type: "bid", bidId: context.params.bidId, ticketId: bid.ticketId }
      );
    }
  });

/**
 * Trigger: Notify vendor when a payment is received (for rent).
 */
exports.onPaymentCreated = firestore
  .document("rentPayments/{paymentId}")
  .onCreate(async (snapshot, context) => {
    const payment = snapshot.data();

    // Notify Landlord/Tenant/Admin as appropriate
    // For rent, we notify the landlord
    const propertyDoc = await admin.firestore().collection("properties").doc(payment.propertyId).get();
    if (propertyDoc.exists) {
      await sendPushNotification(
        propertyDoc.data().landlordId,
        "Rent Payment Received! 💰",
        `You have received a rent payment of AED ${payment.amount} for "${payment.monthKey}"`,
        { type: "payment", paymentId: context.params.paymentId, propertyId: payment.propertyId }
      );
    }
  });

/**
 * Trigger: Notify involved parties when a ticket is updated (status changes).
 */
exports.onTicketUpdated = firestore
  .document("maintenance_tickets/{ticketId}")
  .onUpdate(async (change, context) => {
    const newData = change.after.data();
    const oldData = change.before.data();

    // Only notify if status changed
    if (newData.status !== oldData.status) {
      const title = "Ticket Update";
      const body = `"${newData.title}" status changed from ${oldData.status} to ${newData.status}`;
      const data = { type: "ticket_update", ticketId: context.params.ticketId };

      const recipients = [newData.tenantId, newData.landlordId, newData.assignedVendorId].filter(id => id);

      for (const userId of [...new Set(recipients)]) {
        await sendPushNotification(userId, title, body, data);
      }
    }
  });

/**
 * Trigger: Notify user when a history event is created for them.
 */
exports.onHistoryCreated = firestore
  .document("historyEvents/{historyId}")
  .onCreate(async (snapshot, context) => {
    const history = snapshot.data();
    const { userId, title, details } = history;

    if (userId) {
      await sendPushNotification(userId, title, details || "New activity logged", {
        type: "history",
        historyId: context.params.historyId
      });
    }
  });