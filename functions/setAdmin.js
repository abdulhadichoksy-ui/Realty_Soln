// This is a one-time use script to set an admin claim.
const admin = require("firebase-admin");

// --- IMPORTANT: UPDATE THESE TWO VALUES ---
// WARNING: The service-account-key.json file contains sensitive credentials
// and should NEVER be committed to version control or deployed to Netlify.
// It is already added to .gitignore and .netlifyignore.
// Download it from Firebase Console > Project Settings > Service Accounts
const serviceAccount = require("./service-account-key.json"); // Path to your key file
const uid = "jWwJVJm0PyNdY33axE1nr648WQo1"; // The UID you copied from the console
// --- END OF IMPORTANT SECTION ---

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount)
});

// Set the custom claim
admin.auth().setCustomUserClaims(uid, { role: "Admin" }).then(() => {
  console.log(`Success! Custom claim set for user: ${uid}`);
  process.exit(0);
}).catch((error) => {
  console.error("Error setting custom claim:", error);
  process.exit(1);
});